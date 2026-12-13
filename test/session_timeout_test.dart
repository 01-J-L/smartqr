import 'package:flutter_test/flutter_test.dart';

import 'package:smartqr/database.dart';
import 'package:smartqr/login.dart';
import 'package:smartqr/main.dart';

Map<String, dynamic> _student() => <String, dynamic>{
      'id': 1,
      'student_id': '2025-00123',
      'full_name': 'Test Student',
      'role': 'student',
    };

void main() {
  testWidgets('signs out after 30 idle minutes, warning first', (tester) async {
    Session.user = _student();
    addTearDown(Session.clear);

    await tester.pumpWidget(const MyApp());
    await tester.pump();

    // One minute before expiry the user is warned.
    await tester.pump(const Duration(minutes: 29));
    await tester.pump();
    expect(find.text('Session expiring'), findsOneWidget);

    // Ignoring the warning signs everyone out, whatever their role.
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(Session.user, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('touching the app restarts the 30 minute countdown',
      (tester) async {
    Session.user = _student();
    addTearDown(Session.clear);

    await tester.pumpWidget(const MyApp());
    await tester.pump();

    await tester.pump(const Duration(minutes: 20));
    await tester.tap(find.text('LOGIN'));
    await tester.pump(const Duration(milliseconds: 300));

    // 40 minutes since login but only 20 since the last touch: still in.
    await tester.pump(const Duration(minutes: 20));
    expect(Session.user, isNotNull);

    // 31 minutes without touching: out.
    await tester.pump(const Duration(minutes: 11));
    await tester.pump();
    expect(Session.user, isNull);
  });
}
