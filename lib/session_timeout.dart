import 'dart:async';

import 'package:flutter/material.dart';

import 'app_navigator.dart';
import 'call_service.dart';
import 'database.dart';

/// Wraps the whole app and signs the user out after [idleLimit] without any
/// interaction, for every role (student, staff, admin).
///
/// The countdown only runs while the app is in the foreground and restarts
/// whenever the app comes back to the screen, so a student who pockets the
/// phone while waiting for their turn keeps receiving call alerts instead of
/// being logged out mid-wait.
class SessionIdleMonitor extends StatefulWidget {
  const SessionIdleMonitor({super.key, required this.child});

  static const Duration idleLimit = Duration(minutes: 30);
  static const Duration _warnBefore = Duration(minutes: 29);

  final Widget child;

  /// Message picked up by the login screen after an automatic sign-out.
  static String? expiredMessage;

  static String? takeExpiredMessage() {
    final message = expiredMessage;
    expiredMessage = null;
    return message;
  }

  @override
  State<SessionIdleMonitor> createState() => _SessionIdleMonitorState();
}

class _SessionIdleMonitorState extends State<SessionIdleMonitor>
    with WidgetsBindingObserver {
  Timer? _warnTimer;
  Timer? _expireTimer;
  bool _inForeground = true;
  bool _warningVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arm();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _warnTimer?.cancel();
    _expireTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _inForeground = true;
      _arm();
      // Hand the background watcher a fresh access token.
      unawaited(CallService.sync());
    } else {
      // No countdown while the phone is locked or the app is in the
      // background: the session is only "used up" while the screen is on.
      _inForeground = false;
      _pause();
    }
  }

  void _arm() {
    _pause();
    if (!_inForeground) return;
    _warnTimer = Timer(SessionIdleMonitor._warnBefore, _showWarning);
    _expireTimer = Timer(SessionIdleMonitor.idleLimit, _expire);
  }

  void _pause() {
    _warnTimer?.cancel();
    _warnTimer = null;
    _expireTimer?.cancel();
    _expireTimer = null;
  }

  void _showWarning() {
    if (_warningVisible || !_inForeground || Session.user == null) return;
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;

    _warningVisible = true;
    showDialog<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Session expiring',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1B2A7B),
            ),
          ),
          content: const Text(
            'You will be signed out in 1 minute because the app has not '
            'been used for 30 minutes.',
            style: TextStyle(fontSize: 13.5, color: Color(0xFF6B7280)),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _forceLogout();
              },
              child: const Text(
                'LOG OUT',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFDC2626),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _arm();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B2A7B),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('STAY SIGNED IN'),
            ),
          ],
        );
      },
    ).whenComplete(() => _warningVisible = false);
  }

  void _expire() {
    _pause();
    _warningVisible = false;
    if (Session.user == null) {
      // Already on the login screen; keep the timers idling.
      _arm();
      return;
    }
    _forceLogout();
  }

  void _forceLogout() {
    Session.clear();
    SessionIdleMonitor.expiredMessage =
        'Your session expired after 30 minutes of inactivity. '
        'Please log in again.';
    appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/',
      (route) => false,
    );
    _arm();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        // Any tap restarts the 30 minute countdown.
        if (_warningVisible) return;
        _arm();
      },
      child: widget.child,
    );
  }
}
