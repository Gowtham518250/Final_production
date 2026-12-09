import 'package:flutter/material.dart';

/// Widget that highlights a target element during tour.
/// Shows animated border and glow effect.
class TourHighlight extends StatefulWidget {
  /// Unique key for this highlight target
  final String targetKey;
  
  /// The child widget to highlight
  final Widget child;
  
  /// Whether this widget should be highlighted
  final bool isHighlighted;
  
  /// Border radius for the highlight
  final double borderRadius;
  
  /// Border width
  final double borderWidth;
  
  /// Glow color
  final Color glowColor;

  const TourHighlight({
    Key? key,
    required this.targetKey,
    required this.child,
    this.isHighlighted = false,
    this.borderRadius = 12,
    this.borderWidth = 3,
    this.glowColor = const Color(0xFF4F46E5),
  }) : super(key: key);

  @override
  State<TourHighlight> createState() => _TourHighlightState();
}

class _TourHighlightState extends State<TourHighlight>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late Animation<Color?> _colorAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _colorAnimation = ColorTween(
      begin: widget.glowColor.withOpacity(0.3),
      end: widget.glowColor.withOpacity(0.6),
    ).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(TourHighlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isHighlighted != widget.isHighlighted) {
      if (widget.isHighlighted) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isHighlighted) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: Listenable.merge([_pulseAnimation, _colorAnimation]),
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: Color.lerp(
                widget.glowColor,
                const Color(0xFF7C3AED),
                _pulseAnimation.value,
              )!,
              width: widget.borderWidth,
            ),
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: [
              BoxShadow(
                color: _colorAnimation.value ?? widget.glowColor,
                blurRadius: 20 + (_pulseAnimation.value * 10),
                spreadRadius: 5 + (_pulseAnimation.value * 5),
              ),
            ],
          ),
          child: widget.child,
        );
      },
    );
  }
}

/// Registry for tour highlight targets.
/// Use this to register and find widgets that can be highlighted.
class TourHighlightRegistry {
  static final TourHighlightRegistry instance = TourHighlightRegistry._();
  
  final Map<String, GlobalKey> _keys = {};
  
  TourHighlightRegistry._();
  
  /// Register a widget for highlighting.
  GlobalKey register(String targetKey) {
    if (!_keys.containsKey(targetKey)) {
      _keys[targetKey] = GlobalKey();
    }
    return _keys[targetKey]!;
  }
  
  /// Get the GlobalKey for a target.
  GlobalKey? getKey(String targetKey) {
    return _keys[targetKey];
  }
  
  /// Check if a target is registered.
  bool hasTarget(String targetKey) {
    return _keys.containsKey(targetKey);
  }
  
  /// Clear all registered targets.
  void clear() {
    _keys.clear();
  }
}
