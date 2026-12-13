import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

import 'app_navigator.dart';
import 'database.dart';

/// System notifications plus the long vibration used to reach the student
/// when a staff member calls their queue number.
class AppNotifications {
  AppNotifications._();

  static const String callChannelId = 'queue_call_alerts';
  static const String callChannelName = 'Queue Calls';
  static const String callChannelDescription =
      'Notifies you when a staff member calls your queue number.';

  /// Channel id used by an earlier build; its vibration settings cannot be
  /// changed in place, so it is dropped in favour of [callChannelId].
  static const String _legacyCallChannelId = 'queue_calls';

  /// One shared id so every call replaces the previous notification.
  static const int callNotificationId = 7001;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Sets up the plugin and the high priority call channel. Safe to call on
  /// platforms that have no notification implementation, and safe to call
  /// again from the background service isolate (which passes
  /// [handleTaps] = false, because the app isolate owns the tap action).
  static Future<void> initialize({bool handleTaps = true}) async {
    final InitializationSettings settings = InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse:
            handleTaps ? _onNotificationTapped : null,
      );
      await createChannel(
        AndroidNotificationChannel(
          callChannelId,
          callChannelName,
          description: callChannelDescription,
          importance: Importance.max,
          // The ten second shake is driven from Dart, so it can be cancelled
          // the moment the student taps GOT IT.
          enableVibration: false,
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.deleteNotificationChannel(channelId: _legacyCallChannelId);
    } catch (_) {
      // Desktop/web targets have no channel concept; notifications are a
      // no-op there but the app keeps working.
    }
  }

  /// Creates (or updates) a notification channel. Must run before any
  /// notification posted on that channel.
  static Future<void> createChannel(AndroidNotificationChannel channel) async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
  }

  /// Asks Android 13+/iOS for permission to show notifications and returns
  /// whether alerts are allowed afterwards.
  static Future<bool> requestPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? (await android?.areNotificationsEnabled() ?? true);
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? true;
      }
    } catch (_) {
      // The user can grant notifications later from system settings.
    }
    return true;
  }

  /// Opens this app's notification settings so a blocked alert can be fixed.
  static Future<void> openSettings() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.openAppNotificationSettings();
    } catch (_) {
      // No settings screen on this platform.
    }
  }

  /// Fires the call alert: a heads-up notification and a vibration that runs
  /// for [vibrateFor] (ten seconds) until [stopCallAlert] is called.
  static Future<void> showCalled(
    Map<String, dynamic> ticket, {
    Duration vibrateFor = const Duration(seconds: 10),
  }) async {
    final queueNo = (ticket['queue_no'] as String?) ?? '—';
    final counter = (ticket['counter'] as String?) ?? 'the counter';

    try {
      await _show(
        title: 'IT\'S YOUR TURN!',
        body: 'Proceed to $counter - queue #$queueNo',
        payload: 'called',
      );
    } catch (_) {
      // No notification permission: the vibration below still runs.
    }
    await vibrate(vibrateFor);
  }

  /// Silences the current call: drops the notification and stops the phone
  /// shaking, e.g. when the student taps GOT IT.
  static Future<void> stopCallAlert() async {
    try {
      await _plugin.cancel(id: callNotificationId);
    } catch (_) {
      // Nothing to cancel.
    }
    try {
      await Vibration.cancel();
    } catch (_) {
      // No vibrator to cancel.
    }
  }

  static Future<void> _show({
    required String title,
    required String body,
    required String payload,
  }) async {
    const AndroidNotificationDetails android = AndroidNotificationDetails(
      callChannelId,
      callChannelName,
      channelDescription: callChannelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: false,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.call,
      ticker: 'Queue call',
    );
    const DarwinNotificationDetails iOS = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _plugin.show(
      id: callNotificationId,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: android,
        iOS: iOS,
      ),
      payload: payload,
    );
  }

  /// Vibrates the phone for exactly [duration] (10 seconds for a call).
  static Future<void> vibrate(Duration duration) async {
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(duration: duration.inMilliseconds);
      }
    } catch (_) {
      // No vibrator on this device; the notification still shows.
    }
  }

  static void _onNotificationTapped(NotificationResponse response) {
    unawaited(stopCallAlert());
    if (Session.user == null) return;
    appNavigatorKey.currentState?.pushNamed('/my-queue');
  }
}
