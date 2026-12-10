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

class UserGuidanceSelectionPage extends StatefulWidget {
  const UserGuidanceSelectionPage({super.key, required this.onContinue});

  final UserGuidanceSelectionContinue onContinue;

  @override
  State<UserGuidanceSelectionPage> createState() =>
      _UserGuidanceSelectionPageState();
}

class _UserGuidanceSelectionPageState extends State<UserGuidanceSelectionPage> {
  // Palette
  static const _ink = Color(0xFF071326); // deepest background
  static const _navy = Color(0xFF12386A); // brand navy
  static const _navyMid = Color(0xFF0E2B54);
  static const _teal = Color(0xFF08B995); // brand green
  static const _mint = Color(0xFF2DD4BF); // highlight
  static const _onTeal = Color(0xFF06223F); // text on teal (AA contrast)

  static const Map<String, Map<String, String>> _copy = {
    'en': {
      'tagline': 'Your Shop, Smarter Everyday',
      'language': 'Language',
      'chooseLanguage': 'Choose your language',
      'title': 'How would you like to use the app?',
      'subtitle': 'Choose the option that feels right for you.',
      'listen': 'Listen to this page',
      'seeMore': 'See more',
      'showLess': 'Show less',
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
      'seeMore': 'మరిన్ని చూడండి',
      'showLess': 'తక్కువ చూపించండి',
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
      'seeMore': 'और देखें',
      'showLess': 'कम दिखाएँ',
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
      'seeMore': 'மேலும் காண்க',
      'showLess': 'குறைவாகக் காட்டு',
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
      'seeMore': 'ಇನ್ನಷ್ಟು ನೋಡಿ',
      'showLess': 'ಕಡಿಮೆ ತೋರಿಸಿ',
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
      'seeMore': 'കൂടുതൽ കാണുക',
      'showLess': 'കുറച്ച് കാണിക്കുക',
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
      'seeMore': 'आणखी पहा',
      'showLess': 'कमी दाखवा',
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
      'seeMore': 'વધુ જુઓ',
      'showLess': 'ઓછું બતાવો',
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
      'seeMore': 'ਹੋਰ ਵੇਖੋ',
      'showLess': 'ਘੱਟ ਵਿਖਾਓ',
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
      'seeMore': 'আরও দেখুন',
      'showLess': 'কম দেখান',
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

  Map<String, String> get _labels => _copy[_selectedLanguage] ?? _copy['en']!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        GuidedVoiceService.instance.speakStep(
          'guidanceChoice',
          _selectedLanguage,
        );
      }
    });
  }

  // ---------------------------------------------------------------- logic

  Future<void> _continue({bool? guidedMode}) async {
    if (_saving) return;
    final selectedGuidedMode = guidedMode ?? _guidedMode;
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
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_navyMid, _ink],
            ),
          ),
        ),
        Positioned(
          top: -110,
          right: -90,
          child: _glow(300, _mint.withValues(alpha: 0.30)),
        ),
        Positioned(
          bottom: -140,
          left: -120,
          child: _glow(320, const Color(0xFF3848CB).withValues(alpha: 0.28)),
        ),
      ],
    );
  }

  Widget _glow(double size, Color color) => IgnorePointer(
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_teal, _mint],
              ),
              boxShadow: [
                BoxShadow(
                  color: _teal.withValues(alpha: 0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: _onTeal,
              size: 24,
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
                        style: TextStyle(color: Colors.white),
                      ),
                      TextSpan(
                        text: 'MIND',
                        style: TextStyle(color: _mint),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  _labels['tagline']!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _saving ? null : () => _continue(guidedMode: false),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(56, 38),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
              shape: const StadiumBorder(),
            ),
            child: Text(
              _labels['skip']!,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          const _ProgressSegment(active: true),
          const SizedBox(width: 5),
          const _ProgressSegment(active: false),
          const SizedBox(width: 5),
          const _ProgressSegment(active: false),
          const SizedBox(width: 12),
          Text(
            _labels['step']!,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  /// Horizontal, always-visible language chips: easier to discover than a
  /// dropdown for first-time users, and each one is shown in its own script.
  Widget _languageRail() {
    final languages = LanguageProvider.languages;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: languages.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final language = languages[i];
          final code = language['code']!;
          final selected = code == _selectedLanguage;
          return Semantics(
            button: true,
            selected: selected,
            label: language['name'],
            child: GestureDetector(
              onTap: _saving ? null : () => _selectLanguage(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: selected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.08),
                  border: Border.all(
                    color: selected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  language['nativeName']!,
                  style: TextStyle(
                    color: selected ? _navy : Colors.white,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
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
              Text(
                _labels['title']!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.22,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _labels['subtitle']!,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.74),
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 112,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _mint.withValues(alpha: 0.38),
                      _mint.withValues(alpha: 0.04),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
              ),
              Image.asset(
                'assets/shop_keeper.png',
                width: 104,
                height: 104,
                cacheWidth: 220,
                cacheHeight: 220,
                filterQuality: FilterQuality.medium,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.person_rounded,
                  size: 56,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _listenButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedBuilder(
        animation: GuidedVoiceService.instance,
        builder: (context, _) {
          final voice = GuidedVoiceService.instance;
          final active = voice.isSpeaking || voice.isStarting;
          return Semantics(
            button: true,
            label: _labels['listen'],
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _saving
                    ? null
                    : () => active
                          ? voice.stop()
                          : voice.speakStep(
                              'guidanceChoice',
                              _selectedLanguage,
                            ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: active
                        ? _mint.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.08),
                    border: Border.all(
                      color: active
                          ? _mint
                          : Colors.white.withValues(alpha: 0.24),
                      width: active ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [_teal, _mint],
                          ),
                        ),
                        child: active
                            ? const _Equalizer(color: _onTeal)
                            : const Icon(
                                Icons.volume_up_rounded,
                                size: 20,
                                color: _onTeal,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          _labels['listen']!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (active) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.stop_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _choice({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> tileColors,
    required bool guidedMode,
  }) {
    final selected = _guidedMode == guidedMode;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$title. $subtitle',
        child: GestureDetector(
          onTap: () => _selectMode(guidedMode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 92),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.07),
              border: Border.all(
                color: selected
                    ? _mint
                    : Colors.white.withValues(alpha: 0.16),
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _mint.withValues(alpha: 0.35),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: tileColors,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tileColors.last.withValues(alpha: 0.4),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 30, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 240),
                        style: TextStyle(
                          color: selected ? _navy : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.22,
                        ),
                        child: Text(title),
                      ),
                      const SizedBox(height: 5),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 240),
                        style: TextStyle(
                          color: selected
                              ? const Color(0xFF5B6E8A)
                              : Colors.white.withValues(alpha: 0.72),
                          fontSize: 13.5,
                          height: 1.3,
                        ),
                        child: Text(subtitle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('on'),
                          color: _teal,
                          size: 30,
                        )
                      : Icon(
                          Icons.radio_button_unchecked_rounded,
                          key: const ValueKey('off'),
                          color: Colors.white.withValues(alpha: 0.5),
                          size: 30,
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            enabled: enabled,
            label: _labels['continue'],
            child: Material(
              color: Colors.transparent,
              child: Ink(
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: enabled
                        ? const [_teal, _mint]
                        : [
                            _teal.withValues(alpha: 0.55),
                            _mint.withValues(alpha: 0.55),
                          ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _teal.withValues(alpha: enabled ? 0.45 : 0.15),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: enabled ? _continue : null,
                  child: Center(
                    child: _saving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: _onTeal,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _labels['continue']!,
                                style: const TextStyle(
                                  color: _onTeal,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: _onTeal,
                                size: 24,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _labels['later']!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink,
      body: Stack(
        children: [
          Positioned.fill(child: _background()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    _brandHeader(),
                    _progress(),
                    const SizedBox(height: 14),
                    _languageRail(),
                    Expanded(
                      // One entrance moment for the whole content block.
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) => Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(0, 18 * (1 - t)),
                            child: child,
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _hero(),
                              const SizedBox(height: 16),
                              _listenButton(),
                              const SizedBox(height: 10),
                              _choice(
                                title: _labels['independent']!,
                                subtitle: _labels['independentHint']!,
                                icon: Icons.touch_app_rounded,
                                tileColors: const [
                                  Color(0xFF0FB5B5),
                                  Color(0xFF078F98),
                                ],
                                guidedMode: false,
                              ),
                              _choice(
                                title: _labels['guided']!,
                                subtitle: _labels['guidedHint']!,
                                icon: Icons.route_rounded,
                                tileColors: const [
                                  Color(0xFF6C7BFF),
                                  Color(0xFF3848CB),
                                ],
                                guidedMode: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _continueBar(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressSegment extends StatelessWidget {
  const _ProgressSegment({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    width: active ? 34 : 18,
    height: 5,
    decoration: BoxDecoration(
      color: active
          ? const Color(0xFF2DD4BF)
          : Colors.white.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(5),
    ),
  );
}

/// Small animated sound bars shown while the voice guide is speaking.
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
          height: 6 + 12 * t,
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