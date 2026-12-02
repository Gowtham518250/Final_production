import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/features/home/widgets/home_overview.dart';
import 'package:retail_mind/theme/rm_theme.dart';

void main() {
  testWidgets('Home overview fits a 360px phone and shows core actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeOverview(
              shopName: 'Retail Mind Shop',
              isOffline: false,
              todaySales: 123456,
              billCount: 12,
              cashReceived: 50000,
              upiReceived: 70000,
              udhaarGiven: 3456,
              onlineOrders: 4,
              recentBills: const [],
              lowStockCount: 3,
              pendingUdhaarCount: 2,
              pendingOnlineOrders: 1,
              onNewBill: () {},
              onVoiceBill: () {},
              onKhata: () {},
              onStock: () {},
              onOnlineOrders: () {},
              onRecentBills: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Retail Mind Shop'), findsOneWidget);
    expect(find.text('New bill'), findsOneWidget);
    expect(find.text('Voice bill'), findsOneWidget);
    expect(find.text('Total revenue'), findsNothing);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home overview keeps its layout at 1.3x text scale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: HomeOverview(
                shopName: 'Retail Mind Shop',
                isOffline: true,
                todaySales: 12345678,
                billCount: 123,
                cashReceived: 5000000,
                upiReceived: 7000000,
                udhaarGiven: 345678,
                onlineOrders: 4,
                recentBills: const [],
                lowStockCount: 3,
                pendingUdhaarCount: 2,
                pendingOnlineOrders: 1,
                onNewBill: () {},
                onVoiceBill: () {},
                onKhata: () {},
                onStock: () {},
                onOnlineOrders: () {},
                onRecentBills: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New bill'), findsOneWidget);
    expect(find.text('Voice bill'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
