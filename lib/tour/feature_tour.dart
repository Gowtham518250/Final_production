import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../language_provider.dart';
import '../guided_voice_service.dart';
import 'tour_manager.dart';
import 'tour_step.dart';
import 'animated_tour_overlay.dart';

/// Widget that wraps a feature and shows a guided tour on first use.
/// Tours are shown exactly once per feature for new users only.
class FeatureTour extends StatefulWidget {
  /// Unique identifier for this feature
  final String featureId;
  
  /// List of tour steps
  final List<TourStep> steps;
  
  /// The child widget to wrap
  final Widget child;
  
  /// Callback when tour is completed
  final VoidCallback? onTourComplete;
  
  /// Callback when tour is skipped
  final VoidCallback? onTourSkip;
  
  /// Whether to show progress indicator
  final bool showProgress;
  
  /// Delay before showing tour (for smooth entry)
  final Duration entryDelay;

  const FeatureTour({
    Key? key,
    required this.featureId,
    required this.steps,
    required this.child,
    this.onTourComplete,
    this.onTourSkip,
    this.showProgress = true,
    this.entryDelay = const Duration(milliseconds: 500),
  }) : super(key: key);

  @override
  State<FeatureTour> createState() => _FeatureTourState();
}

class _FeatureTourState extends State<FeatureTour>
    with TickerProviderStateMixin {
  int _currentStep = 0;
  bool _isActive = false;
  bool _isInitialized = false;
  bool _isChecking = true;
  
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _checkAndStartTour();
  }

  Future<void> _checkAndStartTour() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      // Check if user is new and tour not completed
      final shouldShow = await TourManager.instance.shouldShowTour(
        widget.featureId,
      );

      if (!mounted) return;

      if (shouldShow && widget.steps.isNotEmpty) {
        // Small delay for smooth entry
        await Future.delayed(widget.entryDelay);
        
        if (mounted) {
          setState(() {
            _isActive = true;
            _isChecking = false;
          });
          _playVoiceInstruction();
        }
      } else {
        setState(() => _isChecking = false);
      }
    } catch (e) {
      // If there's an error, don't show tour
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  void _playVoiceInstruction() {
    final step = widget.steps[_currentStep];
    if (step.voiceText != null) {
      try {
        final languageCode = Provider.of<LanguageProvider>(
          context,
          listen: false,
        ).locale.languageCode;
        
        // Check if guided voice is enabled
        SharedPreferences.getInstance().then((prefs) {
          final guidedMode = prefs.getBool('guided_mode_enabled') ?? false;
          if (guidedMode) {
            // Use existing voice service - speak step by ID
            // Note: Voice service uses predefined steps, not custom text
            GuidedVoiceService.instance.speakStepIfGuided(
              step.id,
              languageCode,
            );
          }
        });
      } catch (e) {
        // Voice service not available, continue without voice
        debugPrint('Voice instruction failed: $e');
      }
    }
  }

  void _nextStep() {
    if (_currentStep < widget.steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      _playVoiceInstruction();
    } else {
      _completeTour();
    }
  }

  void _skipTour() {
    _completeTour();
    widget.onTourSkip?.call();
  }

  void _completeTour() {
    TourManager.instance.markTourCompleted(widget.featureId);
    setState(() => _isActive = false);
    widget.onTourComplete?.call();
  }

  void _backStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _playVoiceInstruction();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show child immediately while checking
    if (_isChecking || !_isActive || widget.steps.isEmpty) {
      return widget.child;
    }

    final currentStep = widget.steps[_currentStep];
    final isLastStep = _currentStep == widget.steps.length - 1;

    return Stack(
      children: [
        // Main content (still interactive)
        widget.child,

        // Tour overlay
        AnimatedTourOverlay(
          step: currentStep,
          onNext: _nextStep,
          onSkip: _skipTour,
          onBack: _currentStep > 0 ? _backStep : null,
          showProgress: widget.showProgress,
          currentStep: _currentStep,
          totalSteps: widget.steps.length,
          isLastStep: isLastStep,
        ),
      ],
    );
  }
}
