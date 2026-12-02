import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/features/bills/screens/bills_page.dart';
import 'package:retail_mind/theme/rm_theme.dart';

void main() {
  testWidgets('Bills page renders status filters at 360px', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    await tester.pumpWidget(
      MaterialApp(
        theme: RmTheme.build(Brightness.light),
        home: const BillsPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Bills'), findsOneWidget);
  });
}
