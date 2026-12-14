import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:retail_mind/editable_bill_draft_card.dart';

void main() {
  Widget host(Map<String, dynamic> draft, Future<void> Function(Map<String, dynamic>) onSave) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: EditableBillDraftCard(draft: draft, onSave: onSave, onDismiss: () {}),
        ),
      ),
    );
  }

  testWidgets('missing price blocks save until filled, then submits fields', (tester) async {
    Map<String, dynamic>? saved;
    final draft = {
      'customer_name': 'Gowtham',
      'customer_phone': '8125436350',
      'missing_fields': ['unit_price'],
      'items': [
        {'product_name': 'Mangoes', 'quantity': 10, 'unit': null, 'unit_price': null, 'missing': ['unit_price']},
      ],
    };
    await tester.pumpWidget(host(draft, (fields) async => saved = fields));

    expect(find.text('Required'), findsOneWidget);
    await tester.tap(find.text('Save & preview'));
    await tester.pump();
    expect(saved, isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Price each'), '1000');
    await tester.tap(find.text('Save & preview'));
    await tester.pump();

    expect(saved, isNotNull);
    expect(saved!['customer_phone'], '8125436350');
    expect((saved!['items'] as List).first['unit_price'], 1000.0);
  });
}

}
