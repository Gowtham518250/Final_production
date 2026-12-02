import '../../../live_translated_text.dart';
import 'package:flutter/material.dart';

enum VoiceState { idle, listening, processing, success, error }

class VoiceBillingAnimation extends StatelessWidget {
  const VoiceBillingAnimation({
    super.key,
    this.onTap,
    this.state = VoiceState.idle,
  });

  final VoidCallback? onTap;
  final VoiceState state;

  Color _stateColor() => switch (state) {
    VoiceState.idle => const Color(0xFF2563EB),
    VoiceState.listening => const Color(0xFF2563EB),
    VoiceState.processing => const Color(0xFFD97706),
    VoiceState.success => const Color(0xFF059669),
    VoiceState.error => const Color(0xFFDC2626),
  };

  IconData _stateIcon() => switch (state) {
    VoiceState.idle => Icons.mic_outlined,
    VoiceState.listening => Icons.mic_outlined,
    VoiceState.processing => Icons.hourglass_empty_outlined,
    VoiceState.success => Icons.check_circle_outlined,
    VoiceState.error => Icons.error_outline,
  };

  String _stateText() => switch (state) {
    VoiceState.idle => 'Tap to start',
    VoiceState.listening => 'Listening',
    VoiceState.processing => 'Processing',
    VoiceState.success => 'Success',
    VoiceState.error => 'Try again',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: _stateText(),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 200,
        height: 200,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _stateColor(),
                shape: BoxShape.circle,
              ),
              child: Icon(_stateIcon(), color: Colors.white, size: 40),
            ),
            const SizedBox(height: 12),
            LiveTranslatedText(
              _stateText(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
