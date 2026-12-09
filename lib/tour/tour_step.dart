import 'package:flutter/foundation.dart';

/// Defines the action type for a tour step.
enum TourAction {
  /// Highlight a widget to draw attention
  highlight,
  
  /// Demonstrate an action with animation
  demonstrate,
  
  /// Wait for user input/interaction
  input,
  
  /// Wait for user confirmation
  confirm,
  
  /// Show information only (no interaction needed)
  info,
}

/// Defines a single step in a feature tour.
class TourStep {
  /// Unique identifier for this step
  final String id;
  
  /// Feature identifier (e.g., 'sales_entry', 'inventory')
  final String featureId;
  
  /// Step title (short, clear)
  final String title;
  
  /// Step description (detailed explanation)
  final String description;
  
  /// Optional voice instruction text (for TTS)
  final String? voiceText;
  
  /// Key of the widget to highlight (optional)
  final String? targetWidgetKey;
  
  /// Type of action for this step
  final TourAction action;
  
  /// Delay before showing this step (optional)
  final Duration? delay;
  
  /// Whether this step can be skipped
  final bool skippable;
  
  /// Callback when this step is completed
  final VoidCallback? onComplete;
  
  /// Custom position for tooltip (optional)
  final TourTooltipPosition? tooltipPosition;
  
  const TourStep({
    required this.id,
    required this.featureId,
    required this.title,
    required this.description,
    this.voiceText,
    this.targetWidgetKey,
    required this.action,
    this.delay,
    this.skippable = true,
    this.onComplete,
    this.tooltipPosition,
  });
  
  @override
  String toString() => 'TourStep($id: $title)';
}

/// Position for tour tooltip relative to target widget.
enum TourTooltipPosition {
  /// Above the target widget
  top,
  
  /// Below the target widget
  bottom,
  
  /// Left of the target widget
  left,
  
  /// Right of the target widget
  right,
  
  /// Center of screen (for general info)
  center,
}

/// Tour configuration for a feature.
class FeatureTourConfig {
  /// Feature identifier
  final String featureId;
  
  /// Tour title
  final String title;
  
  /// Tour description
  final String description;
  
  /// List of tour steps
  final List<TourStep> steps;
  
  /// Whether tour can be skipped entirely
  final bool skippable;
  
  /// Callback when tour is completed
  final VoidCallback? onComplete;
  
  /// Callback when tour is skipped
  final VoidCallback? onSkip;
  
  const FeatureTourConfig({
    required this.featureId,
    required this.title,
    required this.description,
    required this.steps,
    this.skippable = true,
    this.onComplete,
    this.onSkip,
  });
}
