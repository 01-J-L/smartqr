import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database.dart';
import 'public.dart';
import 'supabase_helper.dart';

/// Standalone web entry for the lobby queue display.
///
/// Build with:
///   flutter build web -t lib/public_display_main.dart --release
///
/// Unlike `main.dart` this boots nothing but Supabase reads, so the whole
/// bundle is only the display screen: open the built `build/web` folder on
/// any TV or browser with the link, no login required.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseHelper.supabaseUrl,
    publishableKey: SupabaseHelper.supabasePublishableKey,
  );
  DatabaseHelper.instance = SupabaseHelper();

  runApp(const PublicDisplayApp());
}

class PublicDisplayApp extends StatelessWidget {
  const PublicDisplayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartQR Queue Display',
      debugShowCheckedModeBanner: false,
      home: const QueueDisplayScreen(),
    );
  }
}
