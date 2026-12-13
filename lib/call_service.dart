import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import 'app_notifications.dart';
import 'database.dart';
import 'supabase_helper.dart';

/// Keeps the student reachable while the app is minimised, another app is in
/// front, or the app window has been swiped away.
///
/// Android freezes ordinary background apps within seconds, so this runs as a
/// foreground service: a silent "SmartQR" notification keeps the process
/// alive while a watcher inside the service's own isolate polls the queue
/// over plain HTTP every three seconds, posting the call notification and the
/// ten second vibration even when nothing is on screen.
class CallService {
  CallService._();

  /// Silent channel for the service's own persistent notification.
  static const String watcherChannelId = 'queue_watcher';
  static const int _watcherNotificationId = 112233;
  static const String _studentPrefsKey = 'watcher_student_id';
  static const String _tokenPrefsKey = 'watcher_access_token';

  /// Builds the silent channel and registers the service. Called once from
  /// `main()`; nothing starts until [start].
  static Future<void> configure() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await AppNotifications.createChannel(
        const AndroidNotificationChannel(
          watcherChannelId,
          'Queue watcher',
          description: 'Keeps SmartQR ready to call you when your turn comes.',
          importance: Importance.low,
        ),
      );

      await FlutterBackgroundService().configure(
        iosConfiguration: IosConfiguration(
          autoStart: false,
          onForeground: _onStart,
        ),
        androidConfiguration: AndroidConfiguration(
          onStart: _onStart,
          autoStart: false,
          autoStartOnBoot: false,
          isForegroundMode: true,
          foregroundServiceTypes: const [AndroidForegroundType.dataSync],
          notificationChannelId: watcherChannelId,
          initialNotificationTitle: 'SmartQR',
          initialNotificationContent:
              'Ready to notify you when your turn comes',
          foregroundServiceNotificationId: _watcherNotificationId,
        ),
      );
    } catch (_) {
      // No service on this platform; the UI watcher carries on alone.
    }
  }

  /// Starts watching the signed-in student. Safe to call again on every login.
  static Future<void> start() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final studentId = Session.studentId;
    if (studentId.isEmpty || Session.role != 'student') return;
    try {
      // Written before the service starts so its isolate can read them
      // straight away instead of racing the first "student" event.
      await _remember(studentId, _accessToken());

      final service = FlutterBackgroundService();
      if (!await service.isRunning()) {
        if (!await service.startService()) return;
      }
      _pushIdentity(service, studentId);
    } catch (_) {
      // Service unavailable: the UI watcher keeps alerting on its own.
    }
  }

  /// Re-sends the student id and a fresh access token, e.g. when the app
  /// comes back to the screen. Keeps the background watcher's token usable.
  static Future<void> sync() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (Session.user == null || Session.role != 'student') return;
    try {
      final studentId = Session.studentId;
      if (studentId.isEmpty) return;
      final service = FlutterBackgroundService();
      if (!await service.isRunning()) return;
      await _remember(studentId, _accessToken());
      _pushIdentity(service, studentId);
    } catch (_) {
      // Nothing to sync.
    }
  }

  /// Stops watching and drops the persistent notification (logout).
  static Future<void> stop() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_studentPrefsKey);
      await prefs.remove(_tokenPrefsKey);

      final service = FlutterBackgroundService();
      if (await service.isRunning()) {
        service.invoke('stop');
      }
    } catch (_) {
      // Nothing to stop.
    }
  }

  /// The student tapped GOT IT: the service must not alert that ticket again.
  static void dismissTicket(int ticketId) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      FlutterBackgroundService().invoke('dismissed', {'id': ticketId});
    } catch (_) {
      // Service already gone.
    }
  }

  static String _accessToken() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> _remember(String studentId, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_studentPrefsKey, studentId);
    await prefs.setString(_tokenPrefsKey, token);
  }

  static void _pushIdentity(FlutterBackgroundService service, String id) {
    service.invoke('student', {'id': id, 'token': _accessToken()});
  }

  /// Entry point executed inside the service's own isolate.
  @pragma('vm:entry-point')
  static Future<void> _onStart(ServiceInstance service) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();

    var studentId = '';
    var token = '';
    final announced = <int>{};
    final dismissed = <int>{};

    service.on('stop').listen((_) => service.stopSelf());
    service.on('student').listen((event) {
      final id = (event?['id'] as String?) ?? '';
      if (id != studentId) announced.clear();
      studentId = id;
      token = (event?['token'] as String?) ?? '';
    });
    service.on('dismissed').listen((event) {
      final id = event?['id'];
      if (id is int) {
        announced.add(id);
        dismissed.add(id);
      }
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      studentId = prefs.getString(_studentPrefsKey) ?? '';
      token = prefs.getString(_tokenPrefsKey) ?? '';
    } catch (_) {
      // The login screen pushes the identity over right after the start.
    }

    try {
      // No tap handler here: taps are handled by the app's own isolate.
      await AppNotifications.initialize(handleTaps: false);
    } catch (_) {
      // Posting a notification does not need the tap callback.
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    var checking = false;

    Timer.periodic(const Duration(seconds: 3), (_) async {
      if (checking || studentId.isEmpty) return;
      checking = true;
      try {
        final ticket = await _lastTicket(client, studentId, token);
        if (ticket == null || ticket['status'] != 'SERVING') return;
        final id = ticket['id'];
        if (id is! int) return;
        if (dismissed.contains(id) || !announced.add(id)) return;
        await AppNotifications.showCalled(ticket);
      } catch (_) {
        // Transient network error; the next tick retries.
      } finally {
        checking = false;
      }
    });
  }

  /// One REST call against Supabase. No SDK and no auth session are needed in
  /// this isolate: the publishable key reads the queue, and the student's
  /// access token is sent along for row level security that requires it.
  static Future<Map<String, dynamic>?> _lastTicket(
    HttpClient client,
    String studentId,
    String token,
  ) async {
    final uri = Uri.parse(
      '${SupabaseHelper.supabaseUrl}/rest/v1/queue'
      '?student_id=eq.${Uri.encodeComponent(studentId)}'
      '&status=in.(WAITING,SERVING)'
      '&order=id'
      '&limit=1',
    );

    var rows = await _get(client, uri, token: token);
    if (rows == null && token.isNotEmpty) {
      // Access token expired: fall back to the public key alone.
      rows = await _get(client, uri);
    }
    if (rows == null || rows.isEmpty) return null;
    final first = rows.first;
    return first is Map ? Map<String, dynamic>.from(first) : null;
  }

  static Future<List<dynamic>?> _get(
    HttpClient client,
    Uri uri, {
    String token = '',
  }) async {
    final request = await client.getUrl(uri);
    request.headers.set('apikey', SupabaseHelper.supabasePublishableKey);
    request.headers.set('Accept', 'application/json');
    if (token.isNotEmpty) {
      request.headers.set('Authorization', 'Bearer $token');
    }
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      await response.drain<void>();
      return null;
    }
    final body = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    return decoded is List ? decoded : null;
  }
}
