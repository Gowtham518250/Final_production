import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'guided_voice_service.dart';
import 'language_provider.dart';
import 'widgets/app_pressable.dart';

typedef UserGuidanceSelectionContinue =
    Future<void> Function(
      bool guidedMode,
      String languageCode,
      BuildContext pageContext,
    );

class UserGuidanceSelectionPage extends StatefulWidget {
  const UserGuidanceSelectionPage({super.key, required this.onContinue});

  final UserGuidanceSelectionContinue onContinue;

  @override
  State<UserGuidanceSelectionPage> createState() =>
      _UserGuidanceSelectionPageState();
}

class _UserGuidanceSelectionPageState extends State<UserGuidanceSelectionPage>
    with TickerProviderStateMixin {
  // ------------------------------------------------------------- palette
  // Brand
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF5B6475);
  static const _purple = Color(0xFF5B2CC9);
  static const _purpleSoft = Color(0xFFF4EFFF);
  static const _purpleLine = Color(0xFFD9CCF7);
  static const _orange = Color(0xFFF97316);
  static const _amber = Color(0xFFF59E0B);
  static const _peach = Color(0xFFFFE8CC);
  static const _line = Color(0xFFE5E7EB);

  // Option A — "On my own": confident emerald / teal
  static const _tealDeep = Color(0xFF0F766E);
  static const _tealMid = Color(0xFF14B8A6);
  static const _tealLight = Color(0xFF99F6E4);
  static const _tealSoft = Color(0xFFF0FDFA);
  static const _tealLine = Color(0xFF5EEAD4);

  // Option B — "Guide me": calm, trustworthy blue
  static const _blueDeep = Color(0xFF1D4ED8);
  static const _blueMid = Color(0xFF3B82F6);
  static const _blueLight = Color(0xFFBFDBFE);
  static const _blueSoft = Color(0xFFEFF6FF);
  static const _blueLine = Color(0xFF93C5FD);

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

  /// One-shot ambient entrance. Avoid a perpetual ticker on the onboarding
  /// route so low-end devices can settle and preserve battery.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..forward();

  Map<String, String> get _labels => _copy[_selectedLanguage] ?? _copy['en']!;

  /// Keeps the trailing "?" glued to the last word so it never sits alone.
  String get _title =>
      _labels['title']!.replaceFirstMapped(RegExp(r'\s*\?$'), (_) => '\u2060?');

  @override
  void initState() {
    super.initState();
    _entrance.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Do not autoplay speech before the user chooses guided mode.
        // The page keeps an explicit Listen control for first-time users.
        GuidedVoiceService.instance.speakStepIfGuided(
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
                  colors: [Color(0xFFFFF8F0), Color(0xFFFFFFFF)],
                ),
              ),
            ),
            Positioned(
              top: -90 + 12 * a,
              right: -80 + 10 * b,
              child: _blob(290, _peach.withValues(alpha: 0.8)),
            ),
            Positioned(
              top: 380 + 16 * b,
              left: -140 + 10 * a,
              child: _blob(260, _tealLight.withValues(alpha: 0.35)),
            ),
            Positioned(
              bottom: -120 + 14 * b,
              right: -110 + 12 * a,
              child: _blob(300, _blueLight.withValues(alpha: 0.45)),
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
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/icon.png',
                width: 54,
                height: 54,
                cacheWidth: 192,
                cacheHeight: 192,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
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
      // Extra height + vertical padding so selected-chip shadows are not clipped.
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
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
                Center(child: Container(width: 1, height: 28, color: _line)),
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
            child: AppPressable(
              onPressed: _saving ? null : () => _selectLanguage(code),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                // A non-overshooting curve prevents BoxShadow.lerp from
                // producing a negative blur radius when the selected chip changes.
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: selected ? 18 : 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: selected ? _purple : Colors.white,
                  border: Border.all(color: selected ? _purple : _line),
                  boxShadow: [
                    BoxShadow(
                      color: _purple.withValues(
                        alpha: selected ? 0.30 : 0.0,
                      ),
                      blurRadius: selected ? 14 : 0,
                      offset: selected ? const Offset(0, 5) : Offset.zero,
                    ),
                  ],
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
          child: AnimatedSwitcher(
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
              _title,
              key: ValueKey('t$_selectedLanguage'),
              style: const TextStyle(
                color: _ink,
                fontSize: 25,
                fontWeight: FontWeight.w900,
                height: 1.28,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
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
          width: 158,
          height: 158,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, 4 * math.sin(p)),
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFFFFF3DD), _peach],
                    ),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: _amber.withValues(alpha: 0.28),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/shop_keeper.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomCenter,
                      cacheWidth: 320,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                      // Vector fallback if the PNG is missing.
                      errorBuilder: (_, __, ___) => CustomPaint(
                        painter: _IllustrationPainter(_Illustration.solo),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 2,
                right: 8,
                child: _Sparkle(size: 22, phase: p, offset: 0),
              ),
              Positioned(
                top: 34,
                right: -4,
                child: _Sparkle(size: 12, phase: p, offset: 2.1),
              ),
              Positioned(
                bottom: 14,
                left: -2,
                child: _Sparkle(size: 15, phase: p, offset: 4.0),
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
          child: AppPressable(
            onPressed: _saving
                ? null
                : () => active
                      ? voice.stop()
                      : voice.speakStep('guidanceChoice', _selectedLanguage),
            borderRadius: BorderRadius.circular(999),
            child: AnimatedBuilder(
              animation: _loop,
              builder: (context, child) {
                final pulse = active
                    ? 0.0
                    : (0.5 + 0.5 * math.sin(_loop.value * 2 * math.pi));
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withValues(alpha: 0.08 + 0.12 * pulse),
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
                height: 62,
                padding: const EdgeInsets.fromLTRB(10, 0, 16, 0),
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
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF8B5CF6), _purple],
                        ),
                      ),
                      child: active
                          ? const _Equalizer(color: Colors.white)
                          : const Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 23,
                            ),
                    ),
                    const SizedBox(width: 12),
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
                        active
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_fill_rounded,
                        key: ValueKey(active),
                        color: _orange,
                        size: 34,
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
    required bool guidedMode,
    required _Illustration illustration,
    required List<Color> artColors,
    required Color accent,
    required Color accentSoft,
    required Color accentLine,
    required IconData badgeIcon,
  }) {
    final selected = _guidedMode == guidedMode;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      child: AppPressable(
        onPressed: () => _selectMode(guidedMode),
        borderRadius: BorderRadius.circular(26),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 122),
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected
                  ? [accentSoft, Colors.white]
                  : [Colors.white, Colors.white],
            ),
            border: Border.all(
              color: selected ? accent : _line,
              width: selected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? accent.withValues(alpha: 0.24)
                    : Colors.black.withValues(alpha: 0.05),
                blurRadius: selected ? 28 : 14,
                offset: Offset(0, selected ? 12 : 5),
              ),
            ],
          ),
          child: Row(
            children: [
              // Illustration disc with a small accent badge.
              AnimatedScale(
                scale: selected ? 1.05 : 1,
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutBack,
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: artColors,
                          ),
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: artColors.last.withValues(alpha: 0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            illustration == _Illustration.solo
                                ? 'assets/guidance_independent.png'
                                : 'assets/guidance_guided.png',
                            width: 92,
                            height: 92,
                            cacheWidth: 256,
                            cacheHeight: 256,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => CustomPaint(
                              painter: _IllustrationPainter(illustration),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: Icon(badgeIcon, size: 16, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 260),
                      style: TextStyle(
                        color: selected ? accent : _ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        height: 1.28,
                      ),
                      child: Text(title),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.38,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                switchInCurve: Curves.elasticOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: selected
                    ? Icon(
                        Icons.check_circle_rounded,
                        key: const ValueKey('on'),
                        color: accent,
                        size: 36,
                      )
                    : Icon(
                        Icons.radio_button_unchecked_rounded,
                        key: const ValueKey('off'),
                        color: accentLine,
                        size: 36,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _continueBar() {
    final enabled = !_saving;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            enabled: enabled,
            label: _labels['continue'],
            child: AppPressable(
              onPressed: enabled ? _continue : null,
              enabled: enabled,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                height: 64,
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
                      // A wide, soft glint sweeping across once per cycle.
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
                                alignment: Alignment(-2.6 + 5.2 * sweep, 0),
                                child: FractionallySizedBox(
                                  widthFactor: 0.45,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.white.withValues(alpha: 0),
                                          Colors.white.withValues(alpha: 0.16),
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
        backgroundColor: Colors.white,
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
                      const SizedBox(height: 6),
                      _Reveal(
                        controller: _entrance,
                        begin: 0.16,
                        child: _languageRail(),
                      ),
                      Expanded(
                        // Content spreads out on tall screens, scrolls on short.
                        child: LayoutBuilder(
                          builder: (context, cons) => SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: cons.maxHeight,
                              ),
                              child: IntrinsicHeight(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    8,
                                    20,
                                    12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _Reveal(
                                        controller: _entrance,
                                        begin: 0.24,
                                        child: _hero(),
                                      ),
                                      const SizedBox(height: 4),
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
                                      const Spacer(),
                                      const SizedBox(height: 14),
                                      _Reveal(
                                        controller: _entrance,
                                        begin: 0.38,
                                        child: _listenButton(),
                                      ),
                                      const SizedBox(height: 16),
                                      _Reveal(
                                        controller: _entrance,
                                        begin: 0.46,
                                        child: _choice(
                                          title: _labels['independent']!,
                                          subtitle: _labels['independentHint']!,
                                          guidedMode: false,
                                          illustration: _Illustration.solo,
                                          artColors: const [
                                            _tealLight,
                                            _tealMid,
                                          ],
                                          accent: _tealDeep,
                                          accentSoft: _tealSoft,
                                          accentLine: _tealLine,
                                          badgeIcon: Icons.touch_app_rounded,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      _Reveal(
                                        controller: _entrance,
                                        begin: 0.54,
                                        child: _choice(
                                          title: _labels['guided']!,
                                          subtitle: _labels['guidedHint']!,
                                          guidedMode: true,
                                          illustration: _Illustration.duo,
                                          artColors: const [
                                            _blueLight,
                                            _blueMid,
                                          ],
                                          accent: _blueDeep,
                                          accentSoft: _blueSoft,
                                          accentLine: _blueLine,
                                          badgeIcon: Icons.route_rounded,
                                        ),
                                      ),
                                      const Spacer(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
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
// Illustrations (pure vector — no image assets required)
// ======================================================================

enum _Illustration { solo, duo }

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.kind);

  final _Illustration kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;

    // Soft background accents.
    final soft = Paint()..color = Colors.white.withValues(alpha: 0.30);
    canvas.drawCircle(Offset(s * 0.84, s * 0.20), s * 0.07, soft);
    canvas.drawCircle(Offset(s * 0.14, s * 0.34), s * 0.04, soft);
    canvas.drawCircle(
      Offset(s * 0.5, s * 0.55),
      s * 0.46,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );

    if (kind == _Illustration.solo) {
      _person(
        canvas,
        cx: s * 0.5,
        base: s * 1.02,
        u: s * 0.165,
        skin: const Color(0xFFF1B48A),
        shirt: const Color(0xFFFFF1DC),
        apron: const Color(0xFFF97316),
        hair: const Color(0xFF2B1D16),
        phone: true,
      );
    } else {
      // Helper on the left, shopkeeper on the right.
      _person(
        canvas,
        cx: s * 0.30,
        base: s * 1.02,
        u: s * 0.125,
        skin: const Color(0xFFF4C7A1),
        shirt: const Color(0xFFDCEBFA),
        apron: null,
        hair: const Color(0xFF3B2A20),
        mustache: false,
      );
      _person(
        canvas,
        cx: s * 0.70,
        base: s * 1.02,
        u: s * 0.135,
        skin: const Color(0xFFE9A97C),
        shirt: const Color(0xFFFFF1DC),
        apron: const Color(0xFFF59E0B),
        hair: const Color(0xFF1F1611),
      );
      // Speech bubble with a tick: "I'll show you".
      final bubble = RRect.fromLTRBR(
        s * 0.40,
        s * 0.08,
        s * 0.66,
        s * 0.30,
        Radius.circular(s * 0.07),
      );
      canvas.drawRRect(bubble, Paint()..color = Colors.white);
      final tail = Path()
        ..moveTo(s * 0.47, s * 0.29)
        ..lineTo(s * 0.45, s * 0.38)
        ..lineTo(s * 0.54, s * 0.29)
        ..close();
      canvas.drawPath(tail, Paint()..color = Colors.white);
      final tick = Path()
        ..moveTo(s * 0.46, s * 0.19)
        ..lineTo(s * 0.51, s * 0.245)
        ..lineTo(s * 0.60, s * 0.135);
      canvas.drawPath(
        tick,
        Paint()
          ..color = const Color(0xFF1D4ED8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.035
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void _person(
    Canvas c, {
    required double cx,
    required double base,
    required double u,
    required Color skin,
    required Color shirt,
    required Color hair,
    Color? apron,
    bool mustache = true,
    bool phone = false,
  }) {
    final skinShade = Color.lerp(skin, Colors.black, 0.12)!;
    final r = 1.25 * u;
    final cy = base - 3.95 * u;

    // Body
    c.drawRRect(
      RRect.fromLTRBR(
        cx - 2.3 * u,
        base - 2.6 * u,
        cx + 2.3 * u,
        base + 2.5 * u,
        Radius.circular(1.5 * u),
      ),
      Paint()..color = shirt,
    );
    if (apron != null) {
      c.drawRRect(
        RRect.fromLTRBR(
          cx - 1.4 * u,
          base - 2.25 * u,
          cx + 1.4 * u,
          base + 2.5 * u,
          Radius.circular(0.6 * u),
        ),
        Paint()..color = apron,
      );
      // Apron pocket.
      c.drawRRect(
        RRect.fromLTRBR(
          cx - 0.7 * u,
          base - 0.7 * u,
          cx + 0.7 * u,
          base + 0.2 * u,
          Radius.circular(0.25 * u),
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.10),
      );
    } else {
      // Collar for the plain shirt.
      final collar = Path()
        ..moveTo(cx - 0.55 * u, base - 2.6 * u)
        ..lineTo(cx, base - 1.8 * u)
        ..lineTo(cx + 0.55 * u, base - 2.6 * u)
        ..close();
      c.drawPath(collar, Paint()..color = Colors.white.withValues(alpha: 0.9));
    }

    // Neck
    c.drawRRect(
      RRect.fromLTRBR(
        cx - 0.4 * u,
        base - 3.3 * u,
        cx + 0.4 * u,
        base - 2.4 * u,
        Radius.circular(0.2 * u),
      ),
      Paint()..color = skinShade,
    );

    // Ears + head
    final skinPaint = Paint()..color = skin;
    c.drawCircle(Offset(cx - r, cy + 0.1 * r), 0.2 * r, skinPaint);
    c.drawCircle(Offset(cx + r, cy + 0.1 * r), 0.2 * r, skinPaint);
    c.drawCircle(Offset(cx, cy), r, skinPaint);

    // Hair (clipped cap)
    c.save();
    c.clipRect(
      Rect.fromLTRB(cx - 2 * r, cy - 2 * r, cx + 2 * r, cy - 0.38 * r),
    );
    c.drawCircle(Offset(cx, cy - 0.1 * r), 1.08 * r, Paint()..color = hair);
    c.restore();

    // Eyes
    final eye = Paint()..color = const Color(0xFF2B1D16);
    c.drawCircle(Offset(cx - 0.4 * r, cy + 0.02 * r), 0.09 * r, eye);
    c.drawCircle(Offset(cx + 0.4 * r, cy + 0.02 * r), 0.09 * r, eye);

    // Smile
    c.drawArc(
      Rect.fromCenter(
        center: Offset(cx, cy + 0.5 * r),
        width: 0.6 * r,
        height: 0.36 * r,
      ),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..color = const Color(0xFF7A2E1D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.08 * r
        ..strokeCap = StrokeCap.round,
    );

    // Moustache
    if (mustache) {
      final m = Path()
        ..moveTo(cx - 0.55 * r, cy + 0.42 * r)
        ..quadraticBezierTo(cx - 0.28 * r, cy + 0.2 * r, cx, cy + 0.36 * r)
        ..quadraticBezierTo(
          cx + 0.28 * r,
          cy + 0.2 * r,
          cx + 0.55 * r,
          cy + 0.42 * r,
        );
      c.drawPath(
        m,
        Paint()
          ..color = hair
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.17 * r
          ..strokeCap = StrokeCap.round,
      );
    }

    // Phone + hand
    if (phone) {
      c.save();
      c.translate(cx + 1.25 * u, base - 1.55 * u);
      c.rotate(-0.28);
      c.drawRRect(
        RRect.fromLTRBR(
          -0.5 * u,
          -0.9 * u,
          0.5 * u,
          0.9 * u,
          Radius.circular(0.2 * u),
        ),
        Paint()..color = const Color(0xFF111827),
      );
      c.drawRRect(
        RRect.fromLTRBR(
          -0.4 * u,
          -0.78 * u,
          0.4 * u,
          0.72 * u,
          Radius.circular(0.14 * u),
        ),
        Paint()..color = const Color(0xFF5EEAD4),
      );
      c.restore();
      c.drawCircle(Offset(cx + 0.95 * u, base - 0.9 * u), 0.38 * u, skinPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _IllustrationPainter old) => old.kind != kind;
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

/// Twinkling star used around the hero illustration.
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
          width: 3,
          height: 6 + 14 * t,
          margin: const EdgeInsets.symmetric(horizontal: 1.3),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    ),
  );
}
