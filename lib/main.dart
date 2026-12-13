import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import 'app_navigator.dart';
import 'app_notifications.dart';
import 'call_service.dart';
import 'database.dart';
import 'session_timeout.dart';
import 'supabase_helper.dart';
import 'login.dart';
import 'register.dart';
import 'student_dashboard.dart';
import 'staff_dashboard.dart';
import 'staff_qr.dart';
import 'admin_dashboard.dart';
import 'scanner.dart';
import 'request.dart';
import 'confirmation.dart';
import 'my_qeue.dart';
import 'qeue_management.dart';
import 'call_next.dart';
import 'public.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // One shared online database: every device that opens the app reads and
  // writes the same Supabase project instead of its own local file.
  await Supabase.initialize(
    url: SupabaseHelper.supabaseUrl,
    publishableKey: SupabaseHelper.supabasePublishableKey,
  );
  DatabaseHelper.instance = SupabaseHelper();

  // Local notifications used when a staff member calls a student.
  await AppNotifications.initialize();

  // Foreground service that keeps the call watcher alive in the background.
  await CallService.configure();
  Session.onCleared = CallService.stop;

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartQR',
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      initialRoute: '/',
      // SessionIdleMonitor signs every account out after 30 idle minutes.
      builder: (context, child) => SessionIdleMonitor(
        child: child ?? const SizedBox.shrink(),
      ),
      routes: {
        '/': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/student-dashboard': (context) => const DashboardScreen(),
        '/staff-dashboard': (context) => const StaffPortalScreen(),
        '/staff-qr': (context) => const StaffQrScreen(),
        '/admin-dashboard': (context) => const AdminDashboardScreen(),
        '/scanner': (context) => const ScanQrScreen(),
        '/request': (context) => const RequestServiceScreen(),
        '/confirmation': (context) => const QueueSuccessScreen(),
        '/my-queue': (context) => const MyQueueScreen(),
        '/queue-management': (context) => const QueueManagementPortal(),
        '/call-next': (context) => const CallNextStudentScreen(),
        '/public-display': (context) => const QueueDisplayScreen(),
      },
    );
  }
}
