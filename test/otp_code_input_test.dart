import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/widgets/otp_code_input.dart';

void main() {
  testWidgets('shows placeholder boxes and accepts pasted numeric code', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: Color(0xFFE2E8F0),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.blue, width: 2),
            ),
          ),
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: OtpCodeInput(controller: controller),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('•'), findsNWidgets(6));
    final textField = tester.widget<TextField>(find.byType(TextField));
    final decoration = textField.decoration!;
    expect(decoration.filled, isFalse);
    expect(decoration.fillColor, Colors.transparent);
    expect(decoration.border, InputBorder.none);
    expect(decoration.focusedBorder, InputBorder.none);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final renderedInput = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    expect(renderedInput.decoration.filled, isFalse);
    expect(renderedInput.decoration.border, InputBorder.none);
    await tester.enterText(find.byType(TextField), '12a34567');
    await tester.pump();

    expect(controller.text, '123456');
    expect(find.text('•'), findsNothing);
    for (final digit in '123456'.split('')) {
      expect(find.text(digit), findsOneWidget);
    }
  });
}
