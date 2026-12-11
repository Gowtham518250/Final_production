import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:retail_mind/agent_draft_form_card.dart';

void main() {
  Widget host(
    Map<String, dynamic> draft,
    Future<void> Function(String, Map<String, dynamic>) onSave,
  ) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AgentDraftFormCard(
            draft: draft,
            onSave: onSave,
            onDismiss: () {},
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> khataDraft() => {
        'draft_type': 'KHATA_LEDGER',
        'title': 'Khata entry',
        'missing_fields': ['customer_name', 'customer_phone'],
        'fields': [
          {
            'key': 'customer_name',
            'label': 'Customer name',
            'type': 'text',
            'required': true,
            'value': null,
          },
          {
            'key': 'customer_phone',
            'label': 'Customer phone',
            'type': 'phone',
            'required': true,
            'value': null,
          },
          {
            'key': 'amount',
            'label': 'Amount',
            'type': 'money',
            'required': true,
            'value': '500',
          },
        ],
      };

  testWidgets('either name or phone is enough; blocks until one is given',
      (tester) async {
    String? savedType;
    Map<String, dynamic>? saved;
    await tester.pumpWidget(host(khataDraft(), (type, values) async {
      savedType = type;
      saved = values;
    }));

    await tester.tap(find.text('Save & preview'));
    await tester.pump();
    expect(saved, isNull);

    await tester.enterText(
        find.widgetWithText(TextField, 'Customer name'), 'Ganesh');
    await tester.tap(find.text('Save & preview'));
    await tester.pump();

    expect(savedType, 'KHATA_LEDGER');
    expect(saved!['customer_name'], 'Ganesh');
    expect(saved!['customer_phone'], '');
    expect(saved!['amount'], '500');
  });

  testWidgets('invalid phone is rejected before sending', (tester) async {
    Map<String, dynamic>? saved;
    await tester.pumpWidget(host(khataDraft(), (type, values) async {
      saved = values;
    }));
    await tester.enterText(
        find.widgetWithText(TextField, 'Customer phone'), '12345');
    await tester.tap(find.text('Save & preview'));
    await tester.pump();
    expect(saved, isNull);
    expect(find.text('Enter a valid 10-digit number'), findsOneWidget);
  });
}
