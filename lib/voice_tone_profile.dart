import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared TTS voice selection and smooth prosody defaults across the app.
///
/// Ensures payment alerts, guided onboarding, AI query answers, and home
/// widget summaries all share a clear, unhurried, natural-sounding voice.
class VoiceToneProfile {
  VoiceToneProfile._();

  static const double defaultRate = 0.46;
  static const double defaultPitch = 1.00;

  static final Map<String, Map<String, String>> _voiceCache = {};
  static bool _engineConfigured = false;

  /// Smooth rate and pitch calibrated for `flutter_tts` per language code.
  static ({double rate, double pitch}) prosodyForLanguage(String languageCode) {
    final code = languageCode.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return switch (code) {
      'en' => (rate: 0.46, pitch: 1.00),
      'hi' || 'mr' => (rate: 0.45, pitch: 1.01),
      'te' || 'ta' || 'kn' || 'ml' || 'gu' || 'pa' || 'bn' => (
        rate: 0.44,
        pitch: 1.01,
      ),
      _ => (rate: defaultRate, pitch: defaultPitch),
    };
  }

  /// Prefer Google's TTS engine on Android when installed for clearer neural voices.
  static Future<void> configureEngine(FlutterTts tts) async {
    if (kIsWeb || !Platform.isAndroid || _engineConfigured) return;
    try {
      final rawEngines = await tts.getEngines.timeout(
        const Duration(milliseconds: 800),
        onTimeout: () => null,
      );
      if (rawEngines is List) {
        final engines = rawEngines.map((e) => e.toString()).toList();
        if (engines.contains('com.google.android.tts')) {
          await tts.setEngine('com.google.android.tts');
        }
      }
      _engineConfigured = true;
    } catch (_) {
      // Keep platform default engine if getEngines/setEngine is unsupported.
    }
  }

  /// Scores available TTS voices, strongly preferring neural/natural voices.
  static int scoreVoice(Map<dynamic, dynamic> voice, String targetLocale) {
    final name = (voice['name'] ?? '').toString().toLowerCase();
    final locale = (voice['locale'] ?? '')
        .toString()
        .toLowerCase()
        .replaceAll('_', '-');
    final quality = (voice['quality'] ?? '').toString().toLowerCase();

    var score = 0;
    if (locale == targetLocale) score += 25;
    if (name.contains('neural') ||
        name.contains('wavenet') ||
        name.contains('natural')) {
      score += 60;
    }
    if (name.contains('studio') ||
        name.contains('journey') ||
        name.contains('chirp')) {
      score += 45;
    }
    if (name.contains('network') ||
        name.contains('enhanced') ||
        name.contains('premium')) {
      score += 30;
    }
    if (name.contains('google')) score += 20;
    if (quality.contains('high') || quality == '400' || quality == '500') {
      score += 20;
    }
    if (name.contains('espeak') || name.contains('compact')) score -= 40;
    return score;
  }

  /// Selects and applies the clearest voice for [locale], honoring saved prefs.
  static Future<Map<String, String>?> selectBestVoice(
    FlutterTts tts,
    String locale, {
    bool respectSavedPreference = true,
  }) async {
    final normalizedTarget = locale.trim().toLowerCase().replaceAll('_', '-');
    final languageCode = normalizedTarget.split('-').first;

    if (respectSavedPreference) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedVoice = prefs.getString('selected_tts_voice')?.trim() ?? '';
        final savedLocale =
            prefs.getString('selected_tts_locale')?.trim() ?? '';
        if (savedVoice.isNotEmpty &&
            savedLocale
                .toLowerCase()
                .replaceAll('_', '-')
                .startsWith(languageCode)) {
          final chosen = {'name': savedVoice, 'locale': savedLocale};
          await tts.setVoice(chosen);
          _voiceCache[normalizedTarget] = chosen;
          return chosen;
        }
      } catch (_) {}
    }

    final cached = _voiceCache[normalizedTarget];
    if (cached != null) {
      try {
        await tts.setVoice(cached);
        return cached;
      } catch (_) {
        _voiceCache.remove(normalizedTarget);
      }
    }

    try {
      final rawVoices = await tts.getVoices.timeout(
        const Duration(milliseconds: 800),
        onTimeout: () => null,
      );
      if (rawVoices is! List || rawVoices.isEmpty) return null;

      final candidates = <Map<String, dynamic>>[];
      for (final entry in rawVoices) {
        if (entry is! Map) continue;
        final vLoc = (entry['locale'] ?? '').toString();
        final vName = (entry['name'] ?? '').toString();
        if (vLoc.isEmpty || vName.isEmpty) continue;
        final norm = vLoc.toLowerCase().replaceAll('_', '-');
        if (norm == normalizedTarget ||
            norm == languageCode ||
            norm.startsWith('$languageCode-')) {
          candidates.add(Map<String, dynamic>.from(entry));
        }
      }
      if (candidates.isEmpty) return null;

      candidates.sort(
        (a, b) => scoreVoice(
          b,
          normalizedTarget,
        ).compareTo(scoreVoice(a, normalizedTarget)),
      );
      final best = candidates.first;
      final chosen = {
        'name': best['name'].toString(),
        'locale': best['locale'].toString(),
      };
      await tts.setVoice(chosen);
      _voiceCache[normalizedTarget] = chosen;
      return chosen;
    } catch (_) {
      return null;
    }
  }

  /// Applies Google TTS engine (Android), natural voice, and smooth prosody.
  static Future<void> applySmoothDefaults(
    FlutterTts tts, {
    required String locale,
  }) async {
    await configureEngine(tts);
    await selectBestVoice(tts, locale);
    final prosody = prosodyForLanguage(locale);
    await tts.setSpeechRate(prosody.rate);
    await tts.setPitch(prosody.pitch);
    await tts.setVolume(1.0);
  }
}
