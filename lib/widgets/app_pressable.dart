import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/retail_tokens.dart';

/// House interactive wrapper replacing Material ink ripples on branded surfaces.
///
/// Follows Retail Mind's tactile press feedback (subtle scale + 1px sink),
/// enforces >= 48x48 touch targets when requested, shows a tokenized focus ring
/// for keyboard navigation, emits button semantics, and collapses motion when
/// reduced-motion or low-RAM mode disables animations.
class AppPressable extends StatefulWidget {
  const AppPressable({
    super.key,
    required this.child,
    this.onPressed,
    this.enabled = true,
    this.semanticLabel,
    this.semanticHint,
    this.pressScale = 0.975,
    this.pressSink = 1.0,
    this.borderRadius,
    this.ensureMinTouchTarget = true,
    this.hapticFeedback = false,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final bool enabled;
  final String? semanticLabel;
  final String? semanticHint;
  final double pressScale;
  final double pressSink;
  final BorderRadius? borderRadius;
  final bool ensureMinTouchTarget;
  final bool hapticFeedback;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _pressed = false;
  bool _focused = false;

  void _handleActivate() {
    if (widget.hapticFeedback) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final interactive = widget.enabled && widget.onPressed != null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : RetailTokens.durationPress;
    final activePress = _pressed && interactive;

    Widget content = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      transformAlignment: Alignment.center,
      transform: Matrix4.identity()
        ..translateByDouble(0.0, activePress ? widget.pressSink : 0.0, 0.0, 1.0)
        ..scaleByDouble(
          activePress ? widget.pressScale : 1.0,
          activePress ? widget.pressScale : 1.0,
          1.0,
          1.0,
        ),
      child: widget.child,
    );

    if (!interactive && !widget.enabled) {
      content = Opacity(opacity: tokens.disabledOpacity, child: content);
    }

    if (widget.ensureMinTouchTarget) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: kMinInteractiveDimension,
          minHeight: kMinInteractiveDimension,
        ),
        child: content,
      );
    }

    if (_focused && interactive) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius:
              widget.borderRadius ??
              BorderRadius.circular(RetailTokens.radiusCard),
          border: Border.all(color: tokens.brandPrimary, width: 2),
        ),
        child: content,
      );
    }

    if (widget.semanticLabel != null || widget.semanticHint != null) {
      content = Semantics(
        button: true,
        enabled: interactive,
        label: widget.semanticLabel,
        hint: widget.semanticHint,
        excludeSemantics: widget.semanticLabel != null,
        child: content,
      );
    }

    return FocusableActionDetector(
      enabled: interactive,
      mouseCursor:
          interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onShowFocusHighlight: (focused) {
        if (mounted && _focused != focused) {
          setState(() => _focused = focused);
        }
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<Intent>(
          onInvoke: (_) {
            if (interactive) _handleActivate();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: interactive ? (_) => setState(() => _pressed = true) : null,
        onTapUp: interactive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel:
            interactive ? () => setState(() => _pressed = false) : null,
        onTap: interactive ? _handleActivate : null,
        child: content,
      ),
    );
  }
}

/// Branded primary CTA built on [AppPressable] with zero ink ripple.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.foregroundColor,
    this.trailingIcon,
    this.height = 52.0,
    this.borderRadius = 16.0,
    this.semanticLabel,
  });

  final Widget label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final IconData? trailingIcon;
  final double height;
  final double borderRadius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bg = backgroundColor ?? tokens.brandNavyCta;
    final fg = foregroundColor ?? tokens.textInverse;
    final radius = BorderRadius.circular(borderRadius);
    final enabled = !isLoading && onPressed != null;

    return AppPressable(
      onPressed: enabled ? onPressed : null,
      enabled: enabled,
      borderRadius: radius,
      semanticLabel: semanticLabel,
      child: AnimatedContainer(
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : RetailTokens.durationPress,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: RetailTokens.spaceLg),
        decoration: BoxDecoration(
          color: enabled ? bg : bg.withValues(alpha: tokens.disabledOpacity),
          borderRadius: radius,
        ),
        child: Center(
          child: isLoading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator.adaptive(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: DefaultTextStyle.merge(
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: label,
                      ),
                    ),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: RetailTokens.spaceXs),
                      Icon(trailingIcon, color: fg, size: 20),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
