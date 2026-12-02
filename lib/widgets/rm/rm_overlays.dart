import 'package:flutter/material.dart';

import '../../theme/rm_colors.dart';
import '../../theme/rm_radius.dart';

class RmBottomSheet extends StatelessWidget {
  const RmBottomSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  static Future<T?> show<T>(BuildContext context, {required Widget child}) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(RmRadius.large),
          ),
        ),
        builder: (_) => RmBottomSheet(child: child),
      );
}

class RmDialog extends StatelessWidget {
  const RmDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions,
  });

  final String title;
  final Widget content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) =>
      AlertDialog(title: Text(title), content: content, actions: actions);
}

class RmConfirmDialog extends StatelessWidget {
  const RmConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final VoidCallback onConfirm;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async =>
      (await showDialog<bool>(
        context: context,
        builder: (dialogContext) => RmConfirmDialog(
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          onConfirm: () => Navigator.pop(dialogContext, true),
        ),
      )) ??
      false;

  @override
  Widget build(BuildContext context) => RmDialog(
    title: title,
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: RmColors.error),
        onPressed: onConfirm,
        child: Text(confirmLabel),
      ),
    ],
  );
}

abstract final class RmSnackbar {
  static void show(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  static void success(BuildContext context, String message) =>
      show(context, message);

  static void error(BuildContext context, String message) =>
      show(context, message);

  static void info(BuildContext context, String message) =>
      show(context, message);
}

class RmStepper extends StatelessWidget {
  const RmStepper({super.key, required this.steps, required this.currentStep});

  final List<String> steps;
  final int currentStep;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < steps.length; i++) ...[
        if (i > 0) const Expanded(child: Divider()),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: i <= currentStep
                  ? RmColors.primary
                  : RmColors.slate200,
              foregroundColor: i <= currentStep
                  ? Colors.white
                  : RmColors.slate600,
              child: Text('${i + 1}'),
            ),
            const SizedBox(height: 4),
            Text(steps[i], style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ],
    ],
  );
}
