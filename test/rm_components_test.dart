import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/theme/rm_theme.dart';
import 'package:retail_mind/widgets/rm/rm_components.dart';
import 'package:retail_mind/widgets/rm/rm_overlays.dart';

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('RmAmount and status render in $brightness', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: RmTheme.build(brightness),
          home: const Scaffold(
            body: Column(
              children: [
                RmAmount(123456),
                RmStatusBadge(label: 'Paid', type: RmStatusType.paid),
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('1,23,456'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
    });
  }

  testWidgets('RmButton exposes loading and disabled states', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: const Scaffold(
          body: Column(
            children: [
              RmButton(label: 'Loading', onPressed: null, loading: true),
              RmButton(label: 'Disabled', onPressed: null),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('RmTextField, search and empty/error states render', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: const Scaffold(
          body: Column(
            children: [
              RmTextField(label: 'Amount', prefixText: '₹'),
              RmSearchField(hintText: 'Search bills'),
              RmEmptyState(message: 'No bills yet'),
              RmErrorState(message: 'Could not load bills', onRetry: _noop),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('Search bills'), findsOneWidget);
    expect(find.text('No bills yet'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('RmConfirmDialog and overlay components are accessible', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: RmButton(
              label: 'Delete',
              kind: RmButtonKind.destructive,
              onPressed: () => RmConfirmDialog.show(
                context,
                title: 'Delete bill',
                message: 'This bill will be removed.',
                confirmLabel: 'Delete',
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(find.text('Delete bill'), findsOneWidget);
  });
}

void _noop() {}
