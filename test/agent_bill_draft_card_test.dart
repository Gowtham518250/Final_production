import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:retail_mind/widgets/agent_bill_draft_card.dart';

void main() {
  testWidgets(
    'bill draft prefills customer name and blocks creation until phone is entered',
    (WidgetTester tester) async {
      String? submittedName;
      String? submittedPhone;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AgentBillDraftCard(
                draft: {
                  'customer_name': 'Gowtham',
                  'customer_phone': '',
                  'items': [
                    {
                      'product_name': 'Rice',
                      'quantity': 2,
                      'unit_price': 50,
                    },
                  ],
                },
                isBusy: false,
                onSubmit: (name, phone, items) async {
                  submittedName = name;
                  submittedPhone = phone;
                },
                onDismiss: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Customer name (required)'), findsOneWidget);
      expect(find.text('Customer phone (required)'), findsOneWidget);
      final billFields =
          tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
      expect(billFields[0].controller?.text, 'Gowtham');
      expect(billFields[1].controller?.text, isEmpty);
      expect(submittedName, isNull);

      await tester.tap(find.text('Create bill preview'));
      await tester.pump();

      expect(
        find.text('Enter a valid 10-digit customer phone number.'),
        findsOneWidget,
      );
      expect(submittedName, isNull);
      expect(submittedPhone, isNull);

      await tester.enterText(find.byType(TextFormField).at(1), '9876543210');
      await tester.tap(find.text('Create bill preview'));
      await tester.pump();

      expect(submittedName, 'Gowtham');
      expect(submittedPhone, '9876543210');
    },
  );
}
