import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../live_translated_text.dart';
import '../../../theme/rm_colors.dart';
import '../../../theme/rm_spacing.dart';
import '../../../theme/rm_typography.dart';
import '../../../widgets/dashboard/recent_bill_data.dart';
import '../../../widgets/rm/rm_components.dart';

class HomeOverview extends StatelessWidget {
  const HomeOverview({
    super.key,
    required this.shopName,
    required this.isOffline,
    required this.todaySales,
    required this.billCount,
    required this.cashReceived,
    required this.upiReceived,
    required this.udhaarGiven,
    required this.onlineOrders,
    required this.recentBills,
    required this.lowStockCount,
    required this.pendingUdhaarCount,
    required this.pendingOnlineOrders,
    required this.onNewBill,
    required this.onVoiceBill,
    required this.onKhata,
    required this.onStock,
    required this.onOnlineOrders,
    required this.onRecentBills,
  });

  final String shopName;
  final bool isOffline;
  final double todaySales;
  final int billCount;
  final double cashReceived;
  final double upiReceived;
  final double udhaarGiven;
  final int onlineOrders;
  final List<RecentBillData> recentBills;
  final int lowStockCount;
  final int pendingUdhaarCount;
  final int pendingOnlineOrders;
  final VoidCallback onNewBill;
  final VoidCallback onVoiceBill;
  final VoidCallback onKhata;
  final VoidCallback onStock;
  final VoidCallback onOnlineOrders;
  final VoidCallback onRecentBills;

  String _compactAmount(double amount) => NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  ).format(amount);

  Widget _paymentStat(
    BuildContext context, {
    required String label,
    required double amount,
    required IconData icon,
    required Color color,
  }) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: LiveTranslatedText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _compactAmount(amount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RmTypography.money(
              Theme.of(context).colorScheme.onSurface,
            ).copyWith(fontSize: 14),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              shopName.isEmpty ? 'My Shop' : shopName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(width: RmSpacing.s8),
          RmStatusBadge(
            label: isOffline ? 'Offline — will sync' : 'Synced',
            type: isOffline ? RmStatusType.offline : RmStatusType.synced,
          ),
        ],
      ),
      const SizedBox(height: RmSpacing.s12),
      RmCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: LiveTranslatedText(
                    'Today',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '$billCount ${billCount == 1 ? 'bill' : 'bills'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: RmSpacing.s8),
            Text(
              NumberFormat.currency(
                locale: 'en_IN',
                symbol: '₹',
                decimalDigits: 0,
              ).format(todaySales),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RmTypography.money(
                Theme.of(context).colorScheme.onSurface,
              ).copyWith(fontSize: 26),
            ),
            const SizedBox(height: RmSpacing.s4),
            LiveTranslatedText(
              '$onlineOrders online ${onlineOrders == 1 ? 'order' : 'orders'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: RmSpacing.s16),
            Row(
              children: [
                _paymentStat(
                  context,
                  label: 'Cash',
                  amount: cashReceived,
                  icon: Icons.payments_outlined,
                  color: RmColors.slate600,
                ),
                const SizedBox(width: RmSpacing.s8),
                _paymentStat(
                  context,
                  label: 'UPI',
                  amount: upiReceived,
                  icon: Icons.qr_code_2_outlined,
                  color: RmColors.primary,
                ),
                const SizedBox(width: RmSpacing.s8),
                _paymentStat(
                  context,
                  label: 'Udhaar',
                  amount: udhaarGiven,
                  icon: Icons.menu_book_outlined,
                  color: RmColors.warning,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: RmSpacing.s12),
      Row(
        children: [
          Expanded(
            child: RmButton(label: 'New bill', onPressed: onNewBill),
          ),
          const SizedBox(width: RmSpacing.s8),
          Expanded(
            child: RmButton(
              label: 'Voice bill',
              kind: RmButtonKind.secondary,
              onPressed: onVoiceBill,
            ),
          ),
        ],
      ),
      const SizedBox(height: RmSpacing.s16),
      const RmSectionHeader(title: 'Needs attention'),
      RmCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            if (pendingUdhaarCount > 0)
              RmListTile(
                title: 'Money to collect',
                subtitle:
                    '$pendingUdhaarCount customer${pendingUdhaarCount == 1 ? '' : 's'}',
                leading: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: RmColors.warning,
                ),
                onTap: onKhata,
              ),
            if (lowStockCount > 0)
              RmListTile(
                title: 'Items running low',
                subtitle: '$lowStockCount item${lowStockCount == 1 ? '' : 's'}',
                leading: const Icon(
                  Icons.inventory_2_outlined,
                  color: RmColors.warning,
                ),
                onTap: onStock,
              ),
            if (pendingOnlineOrders > 0)
              RmListTile(
                title: 'Unpaid online orders',
                subtitle:
                    '$pendingOnlineOrders order${pendingOnlineOrders == 1 ? '' : 's'}',
                leading: const Icon(
                  Icons.shopping_bag_outlined,
                  color: RmColors.warning,
                ),
                onTap: onOnlineOrders,
              ),
            if (pendingUdhaarCount == 0 &&
                lowStockCount == 0 &&
                pendingOnlineOrders == 0)
              const RmListTile(
                title: 'Nothing needs attention',
                leading: Icon(
                  Icons.check_circle_outline,
                  color: RmColors.success,
                ),
              ),
          ],
        ),
      ),
      if (recentBills.isNotEmpty) ...[
        const SizedBox(height: RmSpacing.s16),
        RmSectionHeader(title: 'Recent bills', onSeeAll: onRecentBills),
        RmCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < recentBills.take(5).length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  title: LiveTranslatedText(
                    recentBills[i].invoiceNumber.isEmpty
                        ? 'Bill'
                        : recentBills[i].invoiceNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: LiveTranslatedText(
                    recentBills[i].customerName.isEmpty
                        ? 'Walk-in customer'
                        : recentBills[i].customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  leading: const Icon(Icons.receipt_long_outlined),
                  trailing: RmAmount(recentBills[i].totalAmount, compact: true),
                  onTap: onRecentBills,
                ),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: RmSpacing.s16),
    ],
  );
}
