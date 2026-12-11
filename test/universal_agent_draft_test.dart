import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:retail_mind/models/agent_draft.dart';
import 'package:retail_mind/widgets/agent_draft_card.dart';

void main() {
  group('AgentDraft model & AgentDraftCard widget', () {
    test('parses invoice draft with missing unit_price and computes live total', () {
      final draft = AgentDraft.fromJson({
        'draft_id': 'd-1',
        'workflow': 'create_invoice',
        'draft_type': 'CREATE_INVOICE',
        'title': 'Invoice draft',
        'status': 'needs_input',
        'source_channel': 'voice',
        'fields': [
          {
            'key': 'customer_name',
            'label': 'Customer name',
            'type': 'text',
            'required': false,
            'value': 'Gowtham',
            'state': 'valid',
          },
          {
            'key': 'customer_phone',
            'label': 'Customer phone',
            'type': 'phone',
            'required': false,
            'value': null,
            'state': 'optional',
          },
        ],
        'items': [
          {
            'product_name': 'Mango',
            'quantity': 10,
            'unit_price': 50,
            'missing': [],
          },
        ],
        'missing_fields': [],
        'ambiguous_fields': [],
        'validation_errors': [],
      });

      expect(draft.workflow, 'create_invoice');
      expect(draft.sourceChannel, 'voice');
      expect(draft.computedTotal(), 500.0);

      final purchaseOrder = AgentDraft.fromJson({
        'draft_id': 'po-1',
        'workflow': 'create_purchase_order',
        'draft_type': 'CREATE_PURCHASE_ORDER',
        'title': 'Purchase order',
        'status': 'ready',
        'fields': [],
        'items': [
          {'product_name': 'Rice', 'quantity': 4, 'unit_price': 99, 'unit_cost': 12},
        ],
      });
      expect(purchaseOrder.computedTotal(), 48.0);
    });

    testWidgets('renders fields, validation errors, dynamic items, and triggers callbacks', (
      WidgetTester tester,
    ) async {
      bool saved = false;
      bool validated = false;
      bool executed = false;
      bool cancelled = false;

      final draft = AgentDraft.fromJson({
        'draft_id': 'd-2',
        'workflow': 'create_invoice',
        'draft_type': 'CREATE_INVOICE',
        'title': 'Invoice draft',
        'status': 'needs_input',
        'fields': [
          {
            'key': 'customer_name',
            'label': 'Customer name',
            'type': 'text',
            'required': true,
            'value': '',
            'state': 'missing',
            'candidates': [
              {
                'value': '9876543210',
                'customer_name': 'Gowtham',
                'customer_phone': '9876543210',
                'label': 'Gowtham (9876543210)',
              },
            ],
          },
          {
            'key': 'customer_phone',
            'label': 'Customer phone',
            'type': 'phone',
            'required': false,
            'value': '',
            'state': 'optional',
          },
        ],
        'items': [
          {
            'product_name': 'Mango',
            'quantity': 2,
            'unit_price': 60,
            'missing': [],
          },
        ],
        'validation_errors': [
          {'field': 'customer_name', 'message': 'Customer name is required.'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AgentDraftCard(
                draft: draft,
                isBusy: false,
                onSave: (_, __, ___) async => saved = true,
                onValidate: (_, __, ___) async => validated = true,
                onApproveAndExecute: (_, __, ___) async => executed = true,
                onCancel: (_) async => cancelled = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Invoice draft'), findsOneWidget);
      expect(find.text('Needs Input'), findsOneWidget);
      expect(find.text('• Customer name is required.'), findsOneWidget);
      expect(find.text('₹120.00'), findsOneWidget);
      expect(find.text('Gowtham (9876543210)'), findsOneWidget);

      await tester.tap(find.text('Gowtham (9876543210)'));
      await tester.pump();
      final nameField = tester.widget<TextFormField>(
        find.byWidgetPredicate((w) =>
            w is TextFormField && w.decoration?.labelText == 'Customer name *'),
      );
      final phoneField = tester.widget<TextFormField>(
        find.byWidgetPredicate((w) =>
            w is TextFormField && w.decoration?.labelText == 'Customer phone'),
      );
      expect(nameField.controller?.text, 'Gowtham');
      expect(phoneField.controller?.text, '9876543210');

      await tester.tap(find.text('Add item'));
      await tester.pump();
      expect(find.text('Items (2)'), findsOneWidget);

      await tester.tap(find.text('Save Draft'));
      await tester.tap(find.text('Validate'));
      await tester.tap(find.text('Confirm & Execute'));
      await tester.tap(find.text('Cancel'));
      await tester.pump();

      expect(saved, isTrue);
      expect(validated, isTrue);
      expect(executed, isTrue);
      expect(cancelled, isTrue);
    });
  });
}

