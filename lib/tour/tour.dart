/// Guided Tour System for Retail Mind
/// 
/// This library provides animated, non-intrusive guided tours for new users.
/// Tours are shown exactly once per feature and only for new users.
/// 
/// Usage:
/// ```dart
/// FeatureTour(
///   featureId: 'sales_entry',
///   steps: BillingTourSteps.steps,
///   child: YourWidget(),
/// )
/// ```

// Core tour components
export 'tour_manager.dart';
export 'tour_step.dart';
export 'animated_tour_overlay.dart';
export 'feature_tour.dart';
export 'tour_highlight.dart';

// Tour step definitions
export 'tour_steps/billing_tour.dart';
export 'tour_steps/inventory_tour.dart';
export 'tour_steps/khata_tour.dart';
export 'tour_steps/dashboard_tour.dart';
export 'tour_steps/ai_assistant_tour.dart';
