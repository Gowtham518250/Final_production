import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:retail_mind/features/sales_entry/controllers/sales_entry_provider.dart';
import 'package:retail_mind/features/sales_entry/widgets/smart_payment_section.dart';

void main() {
  testWidgets('payment selector fits a narrow screen and toggles UPI', (
    tester,
  ) async {
    final provider = SalesEntryProvider();
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: SingleChildScrollView(
                child: Center(
                  child: SizedBox(
                    width: 360,
                    child: const SmartPaymentSection(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(provider.isOnlinePayment, isFalse);
    expect(find.byType(QrImageView), findsNothing);

    await tester.tap(find.text('UPI / QR'));
    await tester.pumpAndSettle();

    expect(provider.isOnlinePayment, isTrue);
    expect(provider.selectedPaymentMethod, 'UPI');
    expect(find.byType(QrImageView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
