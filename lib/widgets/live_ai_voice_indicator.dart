import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../live_translated_text.dart';
import '../low_memory_performance.dart';

/// Animated vertical equalizer bars showing live acoustic or AI detection activity.
/// Respects [MediaQuery.disableAnimationsOf] so reduced-motion & widget tests remain fast.
class LiveVoiceEqualizer extends StatefulWidget {
  const LiveVoiceEqualizer({
    super.key,
    this.active = true,
    this.barCount = 9,
    this.maxHeight = 26,
    this.minHeight = 5,
    this.barWidth = 3.2,
    this.spacing = 3.0,
    this.primaryColor = const Color(0xFF4F46E5),
    this.secondaryColor = const Color(0xFF14B8A6),
  });

  final bool active;
  final int barCount;
  final double maxHeight;
  final double minHeight;
  final double barWidth;
  final double spacing;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  State<LiveVoiceEqualizer> createState() => _LiveVoiceEqualizerState();
}

class _LiveVoiceEqualizerState extends State<LiveVoiceEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.active) _controller.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && _controller.isAnimating) {
      _controller.stop();
    } else if (!disableAnimations && widget.active && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LiveVoiceEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !disableAnimations) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      if (_controller.isAnimating) _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: widget.maxHeight,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final phase = disableAnimations ? 0.35 : _controller.value * 2 * math.pi;
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(widget.barCount, (index) {
              final wave = widget.active
                  ? 0.5 + 0.5 * math.sin(phase + index * 0.72)
                  : 0.15;
              // Center bars pulse higher for an authentic voice envelope.
              final centerBias =
                  1.0 -
                  ((index - (widget.barCount - 1) / 2).abs() /
                      math.max(1, widget.barCount / 2)) *
                      0.38;
              final height =
                  widget.minHeight +
                  (widget.maxHeight - widget.minHeight) * wave * centerBias;
              final barColor = Color.lerp(
                widget.primaryColor,
                widget.secondaryColor,
                index / math.max(1, widget.barCount - 1),
              )!;
              return Container(
                width: widget.barWidth,
                height: height,
                margin: EdgeInsets.only(
                  right: index == widget.barCount - 1 ? 0 : widget.spacing,
                ),
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(widget.barWidth),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Pulsing radar halo around a voice or AI action widget when [active] is true.
class LiveAiPulseRing extends StatefulWidget {
  const LiveAiPulseRing({
    super.key,
    required this.child,
    this.active = true,
    this.ringColor = const Color(0xFF4F46E5),
    this.maxScale = 1.24,
  });

  final Widget child;
  final bool active;
  final Color ringColor;
  final double maxScale;

  @override
  State<LiveAiPulseRing> createState() => _LiveAiPulseRingState();
}

class _LiveAiPulseRingState extends State<LiveAiPulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.active) _controller.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && _controller.isAnimating) {
      _controller.stop();
    } else if (!disableAnimations && widget.active && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LiveAiPulseRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !disableAnimations) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      if (_controller.isAnimating) _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final scale = 1.0 + (widget.maxScale - 1.0) * t;
            final alpha = (1.0 - t) * 0.42;
            return IgnorePointer(
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.ringColor.withValues(alpha: alpha),
                      width: 2.2,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        widget.child,
      ],
    );
  }
}

/// Elevated live detection banner displaying real-time equalizer motion, pulsing
/// status orb, and clear human status for listening or AI processing.
class LiveAiDetectionBanner extends StatelessWidget {
  const LiveAiDetectionBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.trailingLabel,
    this.isListening = true,
  });

  final String title;
  final String? subtitle;
  final String? trailingLabel;
  final bool isListening;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isListening
        ? const Color(0xFFDC2626)
        : const Color(0xFF4F46E5);
    final secondary = isListening
        ? const Color(0xFFF97316)
        : const Color(0xFF0D9488);
    final bg = isListening
        ? (isDark ? const Color(0xFF2B1218) : const Color(0xFFFFF1F2))
        : (isDark ? const Color(0xFF131D38) : const Color(0xFFEEF2FF));
    final border = primary.withValues(alpha: isDark ? 0.42 : 0.25);
    final textColor = isDark
        ? Colors.white
        : (isListening ? const Color(0xFF991B1B) : const Color(0xFF1E3A8A));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.26 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: LiveVoiceEqualizer(
                active: true,
                barCount: 5,
                maxHeight: 18,
                minHeight: 4,
                barWidth: 2.6,
                spacing: 2.2,
                primaryColor: primary,
                secondaryColor: secondary,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LiveTranslatedText(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  LiveTranslatedText(
                    subtitle!,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: isDark
                          ? Colors.white70
                          : textColor.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingLabel != null && trailingLabel!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                trailingLabel!,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
