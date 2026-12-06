import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../live_translated_text.dart';
import '../controllers/sales_entry_provider.dart';

class SmartPaymentSection extends StatelessWidget {
  const SmartPaymentSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector<SalesEntryProvider, String>(
      selector: (_, state) => state.isOnlinePayment
          ? 'upi:${state.shopName}:${state.totalAmount.toStringAsFixed(2)}'
          : 'cash',
      builder: (context, _, child) {
        final provider = context.read<SalesEntryProvider>();
        final colors = Theme.of(context).colorScheme;
        final amount = NumberFormat.currency(
          locale: 'en_IN',
          symbol: '₹',
          decimalDigits: 2,
        ).format(provider.totalAmount);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LiveTranslatedText(
                'Payment method',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    icon: Icon(Icons.payments_outlined),
                    label: LiveTranslatedText('Cash'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: Icon(Icons.qr_code_2_rounded),
                    label: LiveTranslatedText('UPI / QR'),
                  ),
                ],
                selected: {provider.isOnlinePayment},
                onSelectionChanged: (selection) {
                  provider.setPaymentMethod(selection.first ? 'UPI' : 'Cash');
                },
              ),
              if (provider.isOnlinePayment) ...[
                const SizedBox(height: 16),
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 200,
                        height: 200,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: QrImageView(
                          data:
                              'upi://pay?pa=test@upi&pn=${Uri.encodeComponent(provider.shopName)}&am=${provider.totalAmount.toStringAsFixed(2)}&cu=INR',
                          version: QrVersions.auto,
                          size: 168,
                          backgroundColor: colors.surface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      LiveTranslatedText(
                        'Scan to Pay Exactly $amount',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
