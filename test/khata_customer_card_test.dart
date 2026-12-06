import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/features/khata/widgets/khata_customer_card.dart';

void main() {
  testWidgets('Khata customer card fits narrow width at 1.3x text scale', (
    tester,
  ) async {
    var paidCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: SingleChildScrollView(
              child: SizedBox(
                width: 320,
                child: KhataCustomerCard(
                  name: 'Customer with a long name',
                  phone: '9876543210',
                  balance: '₹1,23,456.78',
                  billCount: 12,
                  isOverdue: true,
                  daysOverdue: 5,
                  deadline: '2026-11-18',
                  onCall: () {},
                  onWhatsApp: () {},
                  onMarkPaid: () => paidCount++,
                  onDeadline: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final layoutException = tester.takeException();
    if (layoutException is FlutterError) {
      debugPrint(
        layoutException.diagnostics.map((diagnostic) => diagnostic.toString()).join('\n'),
      );
    }
    expect(layoutException, isNull);
    expect(find.text('Overdue by 5 days'), findsOneWidget);
    expect(find.bySemanticsLabel('Call'), findsOneWidget);
    expect(find.bySemanticsLabel('WhatsApp'), findsOneWidget);
    expect(find.bySemanticsLabel('Mark paid'), findsOneWidget);
    expect(find.bySemanticsLabel('Deadline'), findsOneWidget);

    await tester.tap(find.text('Mark paid'));
    expect(paidCount, 1);
  });
}
