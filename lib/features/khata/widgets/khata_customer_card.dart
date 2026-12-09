import 'package:flutter/material.dart';

import '../../../live_translated_text.dart';

class KhataCustomerCard extends StatelessWidget {
  const KhataCustomerCard({
    super.key,
    required this.name,
    required this.phone,
    required this.balance,
    required this.billCount,
    required this.isOverdue,
    required this.daysOverdue,
    required this.deadline,
    required this.onCall,
    required this.onWhatsApp,
    required this.onMarkPaid,
    required this.onDeadline,
  });

  final String name;
  final String phone;
  final String balance;
  final int billCount;
  final bool isOverdue;
  final int daysOverdue;
  final String deadline;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onMarkPaid;
  final VoidCallback onDeadline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = isOverdue ? colors.error : const Color(0xFFD97706);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: colors.surfaceContainerHighest,
                child: LiveTranslatedText(
                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      if (phone.isNotEmpty)
                        LiveTranslatedText(
                          phone,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: LiveTranslatedText(
                        balance,
                        maxLines: 1,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    LiveTranslatedText(
                      '$billCount bills',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (deadline.isNotEmpty || isOverdue) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: LiveTranslatedText(
                  isOverdue ? 'Overdue by $daysOverdue days' : 'Due: $deadline',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          const Divider(height: 16),
          Row(
            children: [
              _action(
                context,
                icon: Icons.call_outlined,
                label: 'Call',
                onTap: onCall,
              ),
              _action(
                context,
                icon: Icons.chat_bubble_outline_rounded,
                label: 'WhatsApp',
                onTap: onWhatsApp,
              ),
              _action(
                context,
                icon: Icons.check_circle_outline_rounded,
                label: 'Mark paid',
                onTap: onMarkPaid,
              ),
              _action(
                context,
                icon: Icons.calendar_month_outlined,
                label: 'Deadline',
                onTap: onDeadline,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = label == 'Mark paid'
        ? const Color(0xFF059669)
        : colors.primary;

    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 18, color: color),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
