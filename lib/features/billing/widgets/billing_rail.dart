import 'package:flutter/material.dart';

import '../../../theme/rm_colors.dart';
import '../../../theme/rm_spacing.dart';
import '../../../widgets/rm/rm_components.dart';

class BillingRail extends StatelessWidget {
  const BillingRail({
    super.key,
    required this.itemCount,
    required this.total,
    required this.onCollect,
    required this.collectEnabled,
    this.isOffline = false,
    this.onSave,
    this.onBorrow,
    this.borrowLabel,
  });

  final int itemCount;
  final double total;
  final VoidCallback? onCollect;
  final bool collectEnabled;
  final bool isOffline;
  final VoidCallback? onSave;
  final VoidCallback? onBorrow;
  final String? borrowLabel;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(
        RmSpacing.s16,
        RmSpacing.s12,
        RmSpacing.s16,
        RmSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isOffline)
            const Padding(
              padding: EdgeInsets.only(bottom: RmSpacing.s8),
              child: RmOfflineBanner(),
            ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$itemCount item${itemCount == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: RmSpacing.s4),
                    RmAmount(total),
                  ],
                ),
              ),
              const SizedBox(width: RmSpacing.s12),
              Expanded(
                flex: 2,
                child: RmButton(
                  label: 'Collect ₹${total.toStringAsFixed(0)}',
                  onPressed: collectEnabled ? onCollect : null,
                  icon: Icons.payments_outlined,
                ),
              ),
            ],
          ),
          if (onSave != null || onBorrow != null) ...[
            const SizedBox(height: RmSpacing.s8),
            Row(
              children: [
                if (onSave != null)
                  Expanded(
                    child: RmButton(
                      label: 'Save bill',
                      kind: RmButtonKind.secondary,
                      onPressed: onSave,
                    ),
                  ),
                if (onSave != null && onBorrow != null)
                  const SizedBox(width: RmSpacing.s8),
                if (onBorrow != null)
                  Expanded(
                    child: RmButton(
                      label: borrowLabel ?? 'Udhaar',
                      kind: RmButtonKind.secondary,
                      onPressed: onBorrow,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
