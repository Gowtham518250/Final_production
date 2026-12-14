import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:retail_mind/more_page.dart';
import 'package:retail_mind/owner_mode_access_gate.dart';
import 'package:retail_mind/scoped_shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ScopedSharedPreferences.setCurrentUserId(7123);
  });

  testWidgets('Worker Mode cannot open an owner-only route', (tester) async {
    await ScopedSharedPreferences.setBool('is_staff_mode', true);

    await tester.pumpWidget(
      const MaterialApp(
        home: OwnerModeAccessGate(
          child: Text('Private owner screen'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private owner screen'), findsNothing);
    expect(
      find.text('This section is available only in Owner Mode.'),
      findsOneWidget,
    );
  });

  testWidgets('Separate WORKER login cannot open an owner-only route', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_role', 'WORKER');

    await tester.pumpWidget(
      const MaterialApp(
        home: OwnerModeAccessGate(
          child: Text('Private owner screen'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private owner screen'), findsNothing);
    expect(
      find.text('This section is available only in Owner Mode.'),
      findsOneWidget,
    );
  });

  testWidgets('Owner Mode can open an owner-only route', (tester) async {
    await ScopedSharedPreferences.setBool('is_staff_mode', false);

    await tester.pumpWidget(
      const MaterialApp(
        home: OwnerModeAccessGate(
          child: Text('Private owner screen'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private owner screen'), findsOneWidget);
  });

  testWidgets('Worker More menu hides AI and owner management actions', (
    tester,
  ) async {
    await ScopedSharedPreferences.setBool('is_staff_mode', true);

    await tester.pumpWidget(const MaterialApp(home: MorePage()));
    await tester.pumpAndSettle();

    expect(find.text('AI Ask'), findsNothing);
    expect(find.text('Shop profile'), findsNothing);
    expect(find.text('Staff & workers'), findsNothing);
    expect(find.text('Help & support'), findsNothing);
    expect(find.text('Reports & analytics'), findsNothing);

    // Operational tools remain available to workers.
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
  });
}
