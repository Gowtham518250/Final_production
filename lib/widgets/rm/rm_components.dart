import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../live_translated_text.dart';
import '../../theme/rm_colors.dart';
import '../../theme/rm_radius.dart';
import '../../theme/rm_spacing.dart';
import '../../theme/rm_typography.dart';

class RmScaffold extends StatelessWidget {
  const RmScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: appBar,
    bottomNavigationBar: bottomNavigationBar,
    body: SafeArea(top: false, child: body),
  );
}

class RmAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RmAppBar({super.key, required this.title, this.actions});

  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) =>
      AppBar(title: LiveTranslatedText(title), actions: actions);
}

enum RmButtonKind { primary, secondary, ghost, destructive }

class RmButton extends StatelessWidget {
  const RmButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = RmButtonKind.primary,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final RmButtonKind kind;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final child = loading
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : icon == null
        ? LiveTranslatedText(label)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: RmSpacing.s8),
              LiveTranslatedText(label),
            ],
          );

    final callback = enabled ? onPressed : null;
    if (kind == RmButtonKind.primary || kind == RmButtonKind.destructive) {
      return FilledButton(
        onPressed: callback,
        style: kind == RmButtonKind.destructive
            ? FilledButton.styleFrom(backgroundColor: RmColors.error)
            : null,
        child: child,
      );
    }
    if (kind == RmButtonKind.secondary) {
      return OutlinedButton(onPressed: callback, child: child);
    }
    return TextButton(onPressed: callback, child: child);
  }
}

class RmIconButton extends StatelessWidget {
  const RmIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 24),
      ),
    ),
  );
}

class RmTextField extends StatelessWidget {
  const RmTextField({
    super.key,
    required this.label,
    this.helper,
    this.error,
    this.controller,
    this.prefixText,
  });

  final String label;
  final String? helper;
  final String? error;
  final TextEditingController? controller;
  final String? prefixText;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: RmSpacing.s4),
      TextField(
        controller: controller,
        decoration: InputDecoration(
          helperText: helper,
          errorText: error,
          prefixText: prefixText,
        ),
      ),
    ],
  );
}

class RmSearchField extends StatelessWidget {
  const RmSearchField({
    super.key,
    required this.hintText,
    this.controller,
    this.onChanged,
  });

  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: hintText,
      prefixIcon: const Icon(Icons.search_outlined),
    ),
  );
}

class RmCard extends StatelessWidget {
  const RmCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: padding ?? const EdgeInsets.all(RmSpacing.s16),
      child: child,
    ),
  );
}

class RmListTile extends StatelessWidget {
  const RmListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: leading,
    title: LiveTranslatedText(title),
    subtitle: subtitle == null ? null : LiveTranslatedText(subtitle!),
    trailing: onTap == null
        ? null
        : const Icon(Icons.chevron_right_outlined, size: 24),
    onTap: onTap,
  );
}

class RmSectionHeader extends StatelessWidget {
  const RmSectionHeader({super.key, required this.title, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: RmSpacing.s16,
      vertical: RmSpacing.s8,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: LiveTranslatedText('See all')),
      ],
    ),
  );
}

class RmStatTile extends StatelessWidget {
  const RmStatTile({
    super.key,
    required this.label,
    required this.value,
    this.delta,
  });

  final String label;
  final String value;
  final String? delta;

  @override
  Widget build(BuildContext context) => RmCard(
    padding: const EdgeInsets.all(RmSpacing.s12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LiveTranslatedText(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: RmSpacing.s4),
        Text(
          value,
          style: RmTypography.money(Theme.of(context).colorScheme.onSurface),
        ),
        if (delta != null)
          Text(delta!, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class RmAmount extends StatelessWidget {
  const RmAmount(this.amount, {super.key, this.positive, this.compact = false});

  final double amount;
  final bool? positive;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: compact ? 0 : 2,
    );
    final color = positive == null
        ? Theme.of(context).colorScheme.onSurface
        : positive!
        ? RmColors.success
        : RmColors.error;
    return Text(formatter.format(amount), style: RmTypography.money(color));
  }
}

enum RmStatusType {
  paid,
  unpaid,
  pending,
  udhaar,
  partiallyPaid,
  lowStock,
  outOfStock,
  synced,
  offline,
}

class RmStatusBadge extends StatelessWidget {
  const RmStatusBadge({super.key, required this.label, required this.type});

  final String label;
  final RmStatusType type;

  @override
  Widget build(BuildContext context) {
    final (color, tint) = switch (type) {
      RmStatusType.paid ||
      RmStatusType.synced => (RmColors.success, RmColors.successTint),
      RmStatusType.pending ||
      RmStatusType.udhaar ||
      RmStatusType.lowStock ||
      RmStatusType.partiallyPaid => (RmColors.warning, RmColors.warningTint),
      RmStatusType.unpaid ||
      RmStatusType.outOfStock ||
      RmStatusType.offline => (RmColors.error, RmColors.errorTint),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RmSpacing.s8,
        vertical: RmSpacing.s4,
      ),
      decoration: BoxDecoration(color: tint, borderRadius: RmRadius.input),
      child: LiveTranslatedText(
        label,
        style: RmTypography.body.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class RmSegmentedControl<T> extends StatelessWidget {
  const RmSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  final List<(T, String)> values;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    segments: [
      for (final (value, label) in values)
        ButtonSegment<T>(value: value, label: LiveTranslatedText(label)),
    ],
    selected: {selected},
    onSelectionChanged: (selection) => onSelected(selection.first),
  );
}

class RmQuantityStepper extends StatelessWidget {
  const RmQuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RmIconButton(
        icon: Icons.remove,
        tooltip: 'Decrease quantity',
        onPressed: value > 0 ? () => onChanged(value - 1) : null,
      ),
      SizedBox(
        width: 48,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: RmTypography.money(Theme.of(context).colorScheme.onSurface),
        ),
      ),
      RmIconButton(
        icon: Icons.add,
        tooltip: 'Increase quantity',
        onPressed: () => onChanged(value + 1),
      ),
    ],
  );
}

class RmEmptyState extends StatelessWidget {
  const RmEmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(RmSpacing.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inbox_outlined, size: 48, color: RmColors.slate500),
          const SizedBox(height: RmSpacing.s12),
          LiveTranslatedText(message, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: RmSpacing.s16),
            RmButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    ),
  );
}

class RmErrorState extends StatelessWidget {
  const RmErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) =>
      RmEmptyState(message: message, actionLabel: 'Retry', onAction: onRetry);
}

class RmSkeleton extends StatelessWidget {
  const RmSkeleton({super.key, this.height = 16, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: RmRadius.input,
    ),
  );
}

class RmOfflineBanner extends StatelessWidget {
  const RmOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: RmColors.warningTint,
    padding: const EdgeInsets.symmetric(
      horizontal: RmSpacing.s16,
      vertical: RmSpacing.s8,
    ),
    child: const LiveTranslatedText(
      'Offline — changes will sync when connected',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: RmColors.warning,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
