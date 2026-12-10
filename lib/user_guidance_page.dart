import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'guided_voice_service.dart';
import 'language_provider.dart';

typedef UserGuidanceSelectionContinue =
    Future<void> Function(
      bool guidedMode,
      String languageCode,
      BuildContext pageContext,
    );

class UserGuidancePage extends StatefulWidget {
  const UserGuidancePage({super.key, required this.onContinue});

  final UserGuidanceSelectionContinue onContinue;

  @override
  State<UserGuidancePage> createState() => _UserGuidancePageState();
}

class _UserGuidancePageState extends State<UserGuidancePage>
    with TickerProviderStateMixin {
  // ------------------------------------------------------------- palette
  static const _bg = Color(0xFFFFFFFF);
  static const _ink = Color(0xFF111827);
  static const _muted = Color(0xFF5B6475);
  static const _purple = Color(0xFF5B2CC9);
  static const _purpleSoft = Color(0xFFF4EFFF);
  static const _purpleLine = Color(0xFFD9CCF7);
  static const _orange = Color(0xFFF97316);
  static const _amber = Color(0xFFF59E0B);
  static const _peach = Color(0xFFFFE8CC);
  static const _line = Color(0xFFE5E7EB);

  static const Map<String, Map<String, String>> _copy = {
    'en': {
      'tagline': 'Your Shop, Smarter Everyday',
      'language': 'Language',
      'chooseLanguage': 'Choose your language',
      'title': 'How would you like to use the app?',
      'subtitle': 'Choose the option that feels right for you.',
      'listen': 'Listen to this page',
      'audioHelp': 'Audio help',
      'independent': 'I can use the app on my own',
      'independentHint': 'I’m comfortable exploring by myself.',
      'guided': 'I need step-by-step guidance',
      'guidedHint': 'Show me what to do as I go.',
      'continue': 'Continue',
      'step': 'STEP 1 / 3',
      'skip': 'Skip',
      'later': 'You can change this later in Settings.',
      'saveError': 'Could not save your choice. Please try again.',
    },
    'te': {
      'tagline': 'మీ దుకాణం, ప్రతి రోజూ మరింత మెరుగ్గా',
      'language': 'భాష',
      'chooseLanguage': 'మీ భాషను ఎంచుకోండి',
      'title': 'మీరు యాప్‌ను ఎలా ఉపయోగించాలనుకుంటున్నారు?',
      'subtitle': 'మీకు సరైనదిగా అనిపించే ఎంపికను ఎంచుకోండి.',
      'listen': 'ఈ పేజీని వినండి',
      'audioHelp': 'ఆడియో సహాయం',
      'independent': 'నేను యాప్‌ను స్వయంగా ఉపయోగించగలను',
      'independentHint': 'నేనే సులభంగా ఉపయోగించగలను.',
      'guided': 'నాకు దశలవారీగా మార్గదర్శనం కావాలి',
      'guidedHint': 'నేను ముందుకు వెళ్లే కొద్దీ ఏమి చేయాలో చెప్పండి.',
      'continue': 'కొనసాగించండి',
      'step': 'దశ 1 / 3',
      'skip': 'దాటవేయి',
      'later': 'ఈ ఎంపికను తర్వాత సెట్టింగ్‌లలో మార్చవచ్చు.',
      'saveError': 'మీ ఎంపికను సేవ్ చేయలేకపోయాం. మళ్లీ ప్రయత్నించండి.',
    },
    'hi': {
      'tagline': 'आपकी दुकान, हर दिन और बेहतर',
      'language': 'भाषा',
      'chooseLanguage': 'अपनी भाषा चुनें',
      'title': 'आप ऐप का उपयोग कैसे करना चाहेंगे?',
      'subtitle': 'अपने लिए सही विकल्प चुनें।',
      'listen': 'इस पेज को सुनें',
      'audioHelp': 'ऑडियो सहायता',
      'independent': 'मैं ऐप खुद इस्तेमाल कर सकता/सकती हूँ',
      'independentHint': 'मैं खुद ऐप चलाने में सहज हूँ।',
      'guided': 'मुझे हर कदम पर मार्गदर्शन चाहिए',
      'guidedHint': 'आगे बढ़ते समय मुझे बताते रहें कि क्या करना है।',
      'continue': 'जारी रखें',
      'step': 'चरण 1 / 3',
      'skip': 'छोड़ें',
      'later': 'आप इसे बाद में सेटिंग में बदल सकते हैं।',
      'saveError': 'आपकी पसंद सेव नहीं हुई। कृपया फिर से कोशिश करें।',
    },
    'ta': {
      'tagline': 'உங்கள் கடை, தினமும் மேலும் சிறப்பாக',
      'language': 'மொழி',
      'chooseLanguage': 'உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்',
      'title': 'செயலியை எப்படிப் பயன்படுத்த விரும்புகிறீர்கள்?',
      'subtitle': 'உங்களுக்கு ஏற்ற விருப்பத்தைத் தேர்ந்தெடுக்கவும்.',
      'listen': 'இந்தப் பக்கத்தைக் கேளுங்கள்',
      'audioHelp': 'ஆடியோ உதவி',
      'independent': 'நானே செயலியைப் பயன்படுத்த முடியும்',
      'independentHint': 'நானாகப் பயன்படுத்துவதில் எனக்கு வசதியாக உள்ளது.',
      'guided': 'ஒவ்வொரு படியாகவும் வழிகாட்டுதல் வேண்டும்',
      'guidedHint': 'நான் செல்லச் செல்ல என்ன செய்ய வேண்டும் என்று கூறுங்கள்.',
      'continue': 'தொடரவும்',
      'step': 'படி 1 / 3',
      'skip': 'தவிர்',
      'later': 'இதை பின்னர் அமைப்புகளில் மாற்றலாம்.',
      'saveError':
          'உங்கள் தேர்வைச் சேமிக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.',
    },
    'kn': {
      'tagline': 'ನಿಮ್ಮ ಅಂಗಡಿ, ಪ್ರತಿದಿನ ಇನ್ನಷ್ಟು ಉತ್ತಮ',
      'language': 'ಭಾಷೆ',
      'chooseLanguage': 'ನಿಮ್ಮ ಭಾಷೆಯನ್ನು ಆಯ್ಕೆಮಾಡಿ',
      'title': 'ಆ್ಯಪ್ ಅನ್ನು ನೀವು ಹೇಗೆ ಬಳಸಲು ಬಯಸುತ್ತೀರಿ?',
      'subtitle': 'ನಿಮಗೆ ಸರಿಹೊಂದುವ ಆಯ್ಕೆಯನ್ನು ಆರಿಸಿ.',
      'listen': 'ಈ ಪುಟವನ್ನು ಆಲಿಸಿ',
      'audioHelp': 'ಆಡಿಯೋ ಸಹಾಯ',
      'independent': 'ನಾನು ಆ್ಯಪ್ ಅನ್ನು ಸ್ವತಃ ಬಳಸಬಲ್ಲೆ',
      'independentHint': 'ನಾನೇ ಬಳಸಿಕೊಳ್ಳಲು ನನಗೆ ಅನುಕೂಲವಾಗಿದೆ.',
      'guided': 'ಹಂತ ಹಂತದ ಮಾರ್ಗದರ್ಶನ ಬೇಕು',
      'guidedHint': 'ಮುಂದುವರಿಯುವಾಗ ಏನು ಮಾಡಬೇಕೆಂದು ತಿಳಿಸಿ.',
      'continue': 'ಮುಂದುವರಿಸಿ',
      'step': 'ಹಂತ 1 / 3',
      'skip': 'ಬಿಟ್ಟುಬಿಡಿ',
      'later': 'ಇದನ್ನು ನಂತರ ಸೆಟ್ಟಿಂಗ್‌ಗಳಲ್ಲಿ ಬದಲಾಯಿಸಬಹುದು.',
      'saveError': 'ನಿಮ್ಮ ಆಯ್ಕೆಯನ್ನು ಉಳಿಸಲಾಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.',
    },
    'ml': {
      'tagline': 'നിങ്ങളുടെ കട, ഓരോ ദിവസവും കൂടുതൽ മികവോടെ',
      'language': 'ഭാഷ',
      'chooseLanguage': 'നിങ്ങളുടെ ഭാഷ തിരഞ്ഞെടുക്കുക',
      'title': 'ആപ്പ് എങ്ങനെ ഉപയോഗിക്കാനാണ് നിങ്ങൾ ആഗ്രഹിക്കുന്നത്?',
      'subtitle': 'നിങ്ങൾക്ക് അനുയോജ്യമായ മാർഗം തിരഞ്ഞെടുക്കുക.',
      'listen': 'ഈ പേജ് കേൾക്കുക',
      'audioHelp': 'ഓഡിയോ സഹായം',
      'independent': 'എനിക്ക് ആപ്പ് തനിയെ ഉപയോഗിക്കാം',
      'independentHint': 'സ്വയം ഉപയോഗിക്കാൻ എനിക്ക് ആത്മവിശ്വാസമുണ്ട്.',
      'guided': 'ഘട്ടംഘട്ടമായുള്ള നിർദ്ദേശങ്ങൾ വേണം',
      'guidedHint': 'ഓരോ ഘട്ടത്തിലും എന്ത് ചെയ്യണമെന്ന് പറയുക.',
      'continue': 'തുടരുക',
      'step': 'ഘട്ടം 1 / 3',
      'skip': 'ഒഴിവാക്കുക',
      'later': 'ഇത് പിന്നീട് ക്രമീകരണങ്ങളിൽ മാറ്റാം.',
      'saveError':
          'നിങ്ങളുടെ തിരഞ്ഞെടുപ്പ് സംരക്ഷിക്കാനായില്ല. വീണ്ടും ശ്രമിക്കുക.',
    },
    'mr': {
      'tagline': 'तुमचे दुकान, दररोज अधिक स्मार्ट',
      'language': 'भाषा',
      'chooseLanguage': 'तुमची भाषा निवडा',
      'title': 'तुम्हाला अॅप कसे वापरायचे आहे?',
      'subtitle': 'तुमच्यासाठी योग्य पर्याय निवडा.',
      'listen': 'हे पान ऐका',
      'audioHelp': 'ऑडिओ मदत',
      'independent': 'मी अॅप स्वतः वापरू शकतो/शकते',
      'independentHint': 'मला स्वतः अॅप वापरणे सोयीचे वाटते.',
      'guided': 'मला प्रत्येक टप्प्यावर मार्गदर्शन हवे',
      'guidedHint': 'पुढे जाताना काय करायचे ते मला सांगा.',
      'continue': 'पुढे चला',
      'step': 'टप्पा 1 / 3',
      'skip': 'वगळा',
      'later': 'हे तुम्ही नंतर सेटिंग्जमध्ये बदलू शकता.',
      'saveError': 'तुमची निवड जतन करता आली नाही. पुन्हा प्रयत्न करा.',
    },
    'gu': {
      'tagline': 'તમારી દુકાન, દરરોજ વધુ સ્માર્ટ',
      'language': 'ભાષા',
      'chooseLanguage': 'તમારી ભાષા પસંદ કરો',
      'title': 'તમે એપનો ઉપયોગ કેવી રીતે કરવા માંગો છો?',
      'subtitle': 'તમને યોગ્ય લાગે તે વિકલ્પ પસંદ કરો.',
      'listen': 'આ પેજ સાંભળો',
      'audioHelp': 'ઓડિયો મદદ',
      'independent': 'હું એપ જાતે વાપરી શકું છું',
      'independentHint': 'મને જાતે એપ વાપરવામાં સરળતા છે.',
      'guided': 'મને પગલાં પ્રમાણે માર્ગદર્શન જોઈએ',
      'guidedHint': 'આગળ વધતાં શું કરવું તે મને જણાવો.',
      'continue': 'આગળ વધો',
      'step': 'પગલું 1 / 3',
      'skip': 'છોડો',
      'later': 'તમે આ પછી સેટિંગ્સમાં બદલી શકો છો.',
      'saveError': 'તમારી પસંદગી સાચવી શકાઈ નથી. ફરી પ્રયાસ કરો.',
    },
    'pa': {
      'tagline': 'ਤੁਹਾਡੀ ਦੁਕਾਨ, ਹਰ ਰੋਜ਼ ਹੋਰ ਬਿਹਤਰ',
      'language': 'ਭਾਸ਼ਾ',
      'chooseLanguage': 'ਆਪਣੀ ਭਾਸ਼ਾ ਚੁਣੋ',
      'title': 'ਤੁਸੀਂ ਐਪ ਨੂੰ ਕਿਵੇਂ ਵਰਤਣਾ ਚਾਹੁੰਦੇ ਹੋ?',
      'subtitle': 'ਆਪਣੇ ਲਈ ਢੁੱਕਵਾਂ ਵਿਕਲਪ ਚੁਣੋ।',
      'listen': 'ਇਹ ਪੰਨਾ ਸੁਣੋ',
      'audioHelp': 'ਆਡੀਓ ਮਦਦ',
      'independent': 'ਮੈਂ ਐਪ ਆਪਣੇ ਆਪ ਵਰਤ ਸਕਦਾ/ਸਕਦੀ ਹਾਂ',
      'independentHint': 'ਮੈਨੂੰ ਆਪਣੇ ਆਪ ਐਪ ਵਰਤਣ ਵਿੱਚ ਆਸਾਨੀ ਹੈ।',
      'guided': 'ਮੈਨੂੰ ਕਦਮ-ਦਰ-ਕਦਮ ਸੇਧ ਚਾਹੀਦੀ ਹੈ',
      'guidedHint': 'ਅੱਗੇ ਵਧਦੇ ਹੋਏ ਦੱਸੋ ਕਿ ਕੀ ਕਰਨਾ ਹੈ।',
      'continue': 'ਜਾਰੀ ਰੱਖੋ',
      'step': 'ਪੜਾਅ 1 / 3',
      'skip': 'ਛੱਡੋ',
      'later': 'ਤੁਸੀਂ ਇਸਨੂੰ ਬਾਅਦ ਵਿੱਚ ਸੈਟਿੰਗਾਂ ਵਿੱਚ ਬਦਲ ਸਕਦੇ ਹੋ।',
      'saveError': 'ਤੁਹਾਡੀ ਚੋਣ ਸੰਭਾਲੀ ਨਹੀਂ ਜਾ ਸਕੀ। ਮੁੜ ਕੋਸ਼ਿਸ਼ ਕਰੋ।',
    },
    'bn': {
      'tagline': 'আপনার দোকান, প্রতিদিন আরও স্মার্ট',
      'language': 'ভাষা',
      'chooseLanguage': 'আপনার ভাষা বেছে নিন',
      'title': 'আপনি অ্যাপটি কীভাবে ব্যবহার করতে চান?',
      'subtitle': 'আপনার জন্য উপযুক্ত বিকল্পটি বেছে নিন।',
      'listen': 'এই পৃষ্ঠাটি শুনুন',
      'audioHelp': 'অডিও সহায়তা',
      'independent': 'আমি নিজেই অ্যাপটি ব্যবহার করতে পারি',
      'independentHint': 'নিজে ব্যবহার করতে আমি স্বচ্ছন্দ।',
      'guided': 'ধাপে ধাপে নির্দেশনা চাই',
      'guidedHint': 'এগিয়ে যাওয়ার সময় কী করতে হবে বলুন।',
      'continue': 'চালিয়ে যান',
      'step': 'ধাপ ১ / ৩',
      'skip': 'এড়িয়ে যান',
      'later': 'পরে সেটিংসে এটি পরিবর্তন করতে পারবেন।',
      'saveError': 'আপনার পছন্দ সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
    },
  };

  bool _guidedMode = false;
  bool _saving = false;
  String _selectedLanguage = LanguageProvider.defaultLanguageCode;

  /// One-shot entrance choreography (staggered reveals).
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  /// Endless ambient loop (floating hero, sparkles, shimmer, pulse).
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  Map<String, String> get _labels => _copy[_selectedLanguage] ?? _copy['en']!;

  @override
  void initState() {
    super.initState();
    _entrance.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        GuidedVoiceService.instance.speakStep(
          'guidanceChoice',
          _selectedLanguage,
        );
      }
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    _loop.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- logic

  Future<void> _continue({bool? guidedMode}) async {
    if (_saving) return;
    final selectedGuidedMode = guidedMode ?? _guidedMode;
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    try {
      await widget.onContinue(selectedGuidedMode, _selectedLanguage, context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_labels['saveError']!)));
    }
  }

  void _selectLanguage(String code) {
    if (_selectedLanguage == code) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedLanguage = code);
    unawaited(_applyLanguageChange(code));
  }

  Future<void> _applyLanguageChange(String code) async {
    final voice = GuidedVoiceService.instance;
    voice.registerScreenGuide('guidanceChoice');
    LanguageProvider? languageProvider;
    try {
      languageProvider = context.read<LanguageProvider>();
    } catch (_) {
      languageProvider = null;
    }
    if (languageProvider != null) {
      await languageProvider.setLanguage(code);
      if (!mounted) return;
      if (!voice.isSpeaking && !voice.isStarting) {
        await voice.speakStep('guidanceChoice', code);
      }
    } else {
      await voice.speakStep('guidanceChoice', code);
    }
  }

  void _selectMode(bool guided) {
    if (_saving || _guidedMode == guided) return;
    HapticFeedback.selectionClick();
    setState(() => _guidedMode = guided);
  }

  // ------------------------------------------------------------------ UI

  /// Soft light background with two slowly drifting colour blobs.
  Widget _background() {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) {
        final a = math.sin(_loop.value * 2 * math.pi);
        final b = math.cos(_loop.value * 2 * math.pi);
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFBF6), _bg],
                ),
              ),
            ),
            Positioned(
              top: -90 + 12 * a,
              right: -80 + 10 * b,
              child: _blob(280, _peach.withValues(alpha: 0.75)),
            ),
            Positioned(
              bottom: -120 + 14 * b,
              left: -100 + 12 * a,
              child: _blob(300, _purpleSoft),
            ),
          ],
        );
      },
    );
  }

  Widget _blob(double size, Color color) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    ),
  );

  Widget _brandHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
      child: Row(
        children: [
          // Logo tile with a gentle breathing glow.
          AnimatedBuilder(
            animation: _loop,
            builder: (context, child) {
              final glow = 0.28 + 0.14 * math.sin(_loop.value * 2 * math.pi);
              return Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_orange, _amber],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _orange.withValues(alpha: glow),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: child,
              );
            },
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'RETAIL ',
                        style: TextStyle(color: _ink),
                      ),
                      TextSpan(
                        text: 'MIND',
                        style: TextStyle(color: _purple),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _labels['tagline']!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.25,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _saving ? null : () => _continue(guidedMode: false),
            style: TextButton.styleFrom(
              foregroundColor: _orange,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(48, 40),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _labels['skip']!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: [
          // Active segment fills in on entry.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Container(
              width: 18 + 18 * t,
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(colors: [_orange, _amber]),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const _Dot(),
          const SizedBox(width: 6),
          const _Dot(),
          const SizedBox(width: 14),
          Text(
            _labels['step']!,
            style: const TextStyle(
              color: _orange,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _languageRail() {
    final languages = LanguageProvider.languages;
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: languages.length + 1,
        separatorBuilder: (_, i) => SizedBox(width: i == 0 ? 0 : 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Row(
              children: [
                Semantics(
                  label: _labels['chooseLanguage'],
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: _line),
                    ),
                    child: const Icon(
                      Icons.language_rounded,
                      color: _muted,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(width: 1, height: 28, color: _line),
                const SizedBox(width: 10),
              ],
            );
          }
          final language = languages[index - 1];
          final code = language['code']!;
          final selected = code == _selectedLanguage;
          return Semantics(
            button: true,
            selected: selected,
            label: language['name'],
            child: _Pressable(
              onTap: _saving ? null : () => _selectLanguage(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: selected ? 18 : 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: selected ? _purple : Colors.white,
                  border: Border.all(color: selected ? _purple : _line),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: _purple.withValues(alpha: 0.32),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : const [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: selected
                          ? const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Text(
                      language['nativeName']!,
                      style: TextStyle(
                        color: selected ? Colors.white : _muted,
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hero() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: Text(
                  _labels['title']!,
                  key: ValueKey('t$_selectedLanguage'),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    height: 1.22,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _heroArt(),
      ],
    );
  }

  Widget _heroArt() {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) {
        final p = _loop.value * 2 * math.pi;
        return SizedBox(
          width: 150,
          height: 150,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, 4 * math.sin(p)),
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFFFFF3DD), _peach],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _amber.withValues(alpha: 0.25),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/shop_keeper.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomCenter,
                      cacheWidth: 300,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.person_rounded,
                        size: 64,
                        color: _orange,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 2,
                right: 6,
                child: _Sparkle(size: 20, phase: p, offset: 0),
              ),
              Positioned(
                top: 30,
                right: -4,
                child: _Sparkle(size: 12, phase: p, offset: 2.1),
              ),
              Positioned(
                bottom: 12,
                left: -2,
                child: _Sparkle(size: 14, phase: p, offset: 4.0),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _listenButton() {
    return AnimatedBuilder(
      animation: GuidedVoiceService.instance,
      builder: (context, _) {
        final voice = GuidedVoiceService.instance;
        final active = voice.isSpeaking || voice.isStarting;
        return Semantics(
          button: true,
          label: _labels['listen'],
          child: _Pressable(
            onTap: _saving
                ? null
                : () => active
                      ? voice.stop()
                      : voice.speakStep('guidanceChoice', _selectedLanguage),
            child: AnimatedBuilder(
              animation: _loop,
              builder: (context, child) {
                // Soft pulsing ring while idle to invite a tap.
                final pulse = active
                    ? 0.0
                    : (0.5 + 0.5 * math.sin(_loop.value * 2 * math.pi));
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withValues(alpha: 0.10 + 0.14 * pulse),
                        blurRadius: 10 + 12 * pulse,
                        spreadRadius: 1.5 * pulse,
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: active ? _purpleSoft : Colors.white,
                  border: Border.all(
                    color: active ? _purple : _purpleLine,
                    width: active ? 2 : 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 30,
                      child: active
                          ? const _Equalizer(color: _purple)
                          : const Icon(
                              Icons.volume_up_outlined,
                              color: _purple,
                              size: 28,
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_labels['listen']} • ${_labels['audioHelp']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _purple,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: Icon(
                        active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        key: ValueKey(active),
                        color: _orange,
                        size: 30,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _choice({
    required String title,
    required String subtitle,
    required IconData fallbackIcon,
    required String asset,
    required List<Color> tileColors,
    required bool guidedMode,
  }) {
    final selected = _guidedMode == guidedMode;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$title. $subtitle',
        child: _Pressable(
          onTap: () => _selectMode(guidedMode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 112),
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: selected ? const Color(0xFFF8F5FF) : Colors.white,
              border: Border.all(
                color: selected ? _purple : _line,
                width: selected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? _purple.withValues(alpha: 0.20)
                      : Colors.black.withValues(alpha: 0.05),
                  blurRadius: selected ? 26 : 14,
                  offset: Offset(0, selected ? 10 : 5),
                ),
              ],
            ),
            child: Row(
              children: [
                // Illustration (falls back to a coloured icon tile).
                AnimatedScale(
                  scale: selected ? 1.06 : 1,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: tileColors,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        asset,
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomCenter,
                        cacheWidth: 200,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) =>
                            Icon(fallbackIcon, size: 38, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  switchInCurve: Curves.elasticOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('on'),
                          color: _purple,
                          size: 36,
                        )
                      : const Icon(
                          Icons.radio_button_unchecked_rounded,
                          key: ValueKey('off'),
                          color: Color(0xFFC5CBD6),
                          size: 36,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _continueBar() {
    final enabled = !_saving;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            enabled: enabled,
            label: _labels['continue'],
            child: _Pressable(
              onTap: enabled ? _continue : null,
              child: Container(
                height: 62,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: enabled
                        ? const [_orange, _amber]
                        : [
                            _orange.withValues(alpha: 0.6),
                            _amber.withValues(alpha: 0.6),
                          ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _orange.withValues(alpha: enabled ? 0.38 : 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, _) {
                      // Light sweep across the button once per cycle.
                      final sweep = const Interval(
                        0.55,
                        1.0,
                        curve: Curves.easeInOut,
                      ).transform(_loop.value);
                      final nudge =
                          3.5 * math.sin(_loop.value * 4 * math.pi).abs();
                      return Stack(
                        children: [
                          if (enabled)
                            Positioned.fill(
                              child: Align(
                                alignment: Alignment(-2.2 + 4.4 * sweep, 0),
                                child: FractionallySizedBox(
                                  widthFactor: 0.28,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.white.withValues(alpha: 0),
                                          Colors.white.withValues(alpha: 0.35),
                                          Colors.white.withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Center(
                            child: _saving
                                ? const SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _labels['continue']!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Transform.translate(
                                        offset: Offset(nudge, 0),
                                        child: const Icon(
                                          Icons.arrow_forward_rounded,
                                          color: Colors.white,
                                          size: 26,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _labels['later']!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            Positioned.fill(child: _background()),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    children: [
                      _Reveal(
                        controller: _entrance,
                        begin: 0.0,
                        child: _brandHeader(),
                      ),
                      _Reveal(
                        controller: _entrance,
                        begin: 0.08,
                        child: _progress(),
                      ),
                      const SizedBox(height: 14),
                      _Reveal(
                        controller: _entrance,
                        begin: 0.16,
                        child: _languageRail(),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Reveal(
                                controller: _entrance,
                                begin: 0.24,
                                child: _hero(),
                              ),
                              const SizedBox(height: 6),
                              _Reveal(
                                controller: _entrance,
                                begin: 0.30,
                                child: Text(
                                  _labels['subtitle']!,
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 15,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              _Reveal(
                                controller: _entrance,
                                begin: 0.38,
                                child: _listenButton(),
                              ),
                              _Reveal(
                                controller: _entrance,
                                begin: 0.46,
                                child: _choice(
                                  title: _labels['independent']!,
                                  subtitle: _labels['independentHint']!,
                                  fallbackIcon: Icons.touch_app_rounded,
                                  asset: 'assets/guidance_independent.png',
                                  tileColors: const [
                                    Color(0xFFFFC27A),
                                    Color(0xFFF97316),
                                  ],
                                  guidedMode: false,
                                ),
                              ),
                              _Reveal(
                                controller: _entrance,
                                begin: 0.54,
                                child: _choice(
                                  title: _labels['guided']!,
                                  subtitle: _labels['guidedHint']!,
                                  fallbackIcon: Icons.route_rounded,
                                  asset: 'assets/guidance_guided.png',
                                  tileColors: const [
                                    Color(0xFF9B7BFF),
                                    Color(0xFF5B2CC9),
                                  ],
                                  guidedMode: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _Reveal(
                        controller: _entrance,
                        begin: 0.62,
                        child: _continueBar(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// Helpers
// ======================================================================

/// Fade + rise, driven by a slice of the shared entrance controller.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.controller,
    required this.begin,
    required this.child,
  });

  final AnimationController controller;
  final double begin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final interval = Interval(
      begin,
      math.min(1.0, begin + 0.38),
      curve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        final t = interval.transform(controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Tactile press-down scale for any tappable.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && widget.onTap != null) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
    width: 18,
    height: 6,
    decoration: BoxDecoration(
      color: const Color(0xFFE2E5EC),
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

/// Twinkling four-point star used around the hero illustration.
class _Sparkle extends StatelessWidget {
  const _Sparkle({
    required this.size,
    required this.phase,
    required this.offset,
  });

  final double size;
  final double phase;
  final double offset;

  @override
  Widget build(BuildContext context) {
    final t = 0.5 + 0.5 * math.sin(phase * 2 + offset);
    return Opacity(
      opacity: 0.35 + 0.65 * t,
      child: Transform.rotate(
        angle: 0.4 * math.sin(phase + offset),
        child: Transform.scale(
          scale: 0.7 + 0.5 * t,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: size,
            color: const Color(0xFFF5B83D),
          ),
        ),
      ),
    );
  }
}

/// Animated sound bars shown while the voice guide is speaking.
class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.color});

  final Color color;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(4, (i) {
        final t = math.sin(_controller.value * 2 * math.pi + i * 1.3).abs();
        return Container(
          width: 3.5,
          height: 8 + 16 * t,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    ),
  );
}
