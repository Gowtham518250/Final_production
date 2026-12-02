import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:retail_mind/core/navigation/role_destinations.dart';
import 'package:retail_mind/app_bottom_nav.dart';
import 'package:retail_mind/app_localizations.dart';

void main() {
  test('Owner destinations are limited to five core items', () {
    expect(RoleDestinations.owner.map((item) => item.label).toList(), [
      'Home',
      'Billing',
      'Khata',
      'Stock',
      'More',
    ]);
  });

  test('Worker destinations exclude money totals and owner settings', () {
    expect(RoleDestinations.worker.map((item) => item.label).toList(), [
      'Billing',
      'Attendance',
      'Stock',
    ]);
  });

  test('Customer destinations are customer-only', () {
    expect(RoleDestinations.customer.map((item) => item.label).toList(), [
      'Home',
      'Search',
      'Cart',
      'Orders',
      'Account',
    ]);
  });

  testWidgets('Owner bottom navigation shows five labeled destinations', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'is_staff_mode': false});
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Billing'), findsOneWidget);
    expect(find.text('Khata'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
  });
}
