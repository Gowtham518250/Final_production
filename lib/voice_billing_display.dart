// =============================================================================
// voice_billing_display.dart
//
// DISPLAY-ONLY localisation for voice billing and sales entry.
//
//   The English / catalogue product name is what gets SAVED and what stock is
//   deducted by. This file only decides what the shopkeeper SEES. Nothing here
//   may ever be written back into a ParsedItem, a controller that feeds the
//   bill, or the database.
//
// Everything is offline and deterministic, so it works instantly on low-end
// phones and without network. Callers should try this first and only fall back
// to the network translator (LiveTranslatedText) when a function returns null.
//
// Pure Dart. Phrases below should be reviewed by a native speaker of each
// language before release.
// =============================================================================

class VoiceBillingDisplay {
  VoiceBillingDisplay._();

  static const List<String> _langs = [
    'te',
    'hi',
    'ta',
    'kn',
    'ml',
    'mr',
    'bn',
    'gu',
    'pa',
  ];

  static String _base(String languageCode) =>
      languageCode.trim().toLowerCase().split(RegExp(r'[-_]')).first;

  // ───────────────────────────────────────────────────────────────────────────
  // Product names
  // ───────────────────────────────────────────────────────────────────────────

  /// Order: te, hi, ta, kn, ml, mr, bn, gu, pa.
  static const Map<String, List<String>> _products = {
    'chicken': [
      'చికెన్',
      'चिकन',
      'சிக்கன்',
      'ಚಿಕನ್',
      'ചിക്കൻ',
      'चिकन',
      'চিকেন',
      'ચિકન',
      'ਚਿਕਨ',
    ],
    'mutton': [
      'మటన్',
      'मटन',
      'மட்டன்',
      'ಮಟನ್',
      'മട്ടൺ',
      'मटण',
      'মটন',
      'મટન',
      'ਮਟਨ',
    ],
    'fish': [
      'చేప',
      'मछली',
      'மீன்',
      'ಮೀನು',
      'മീൻ',
      'मासा',
      'মাছ',
      'માછલી',
      'ਮੱਛੀ',
    ],
    'egg': [
      'గుడ్డు',
      'अंडा',
      'முட்டை',
      'ಮೊಟ್ಟೆ',
      'മുട്ട',
      'अंडे',
      'ডিম',
      'ઈંડું',
      'ਆਂਡਾ',
    ],
    'biryani': [
      'బిర్యానీ',
      'बिरयानी',
      'பிரியாணி',
      'ಬಿರಿಯಾನಿ',
      'ബിരിയാണി',
      'बिर्याणी',
      'বিরিয়ানি',
      'બિરયાની',
      'ਬਿਰਯਾਨੀ',
    ],
    'rice': [
      'బియ్యం',
      'चावल',
      'அரிசி',
      'ಅಕ್ಕಿ',
      'അരി',
      'तांदूळ',
      'চাল',
      'ચોખા',
      'ਚੌਲ',
    ],
    'sugar': [
      'చక్కెర',
      'चीनी',
      'சர்க்கரை',
      'ಸಕ್ಕರೆ',
      'പഞ്ചസാര',
      'साखर',
      'চিনি',
      'ખાંડ',
      'ਖੰਡ',
    ],
    'salt': [
      'ఉప్పు',
      'नमक',
      'உப்பு',
      'ಉಪ್ಪು',
      'ഉപ്പ്',
      'मीठ',
      'নুन',
      'મીઠું',
      'ਲੂਣ',
    ],
    'oil': [
      'నూనె',
      'तेल',
      'எண்ணெய்',
      'ಎಣ್ಣೆ',
      'എണ്ണ',
      'तेल',
      'তেল',
      'તેલ',
      'ਤੇਲ',
    ],
    'beans': [
      'బీన్స్',
      'फली',
      'பயறு',
      'ಹುಲಿಕಾಯి',
      'ബീൻസ്',
      'शेंग',
      'শিম',
      'ફલી',
      'ਲੋਬੀਆ',
    ],
    'beetroot': [
      'బీట్‌రూట్',
      'चुकंदर',
      'பீட்ரூட்',
      'ಬೀಟ್‌ರೂಟ್',
      'ബീറ്റ്റൂട്ട്',
      'बीट',
      'বিট',
      'બીટરૂટ',
      'ਚੁਕੰਦਰ',
    ],
    'cabbage': [
      'క్యాబేజ్',
      'पत्ता गोभी',
      'முள்ளங்கீ',
      'ಎಲೆಕೋಸು',
      'കാബേജി',
      'कोबी',
      'বাঁধাকপি',
      'કોબીજ',
      'ਗੋਭੀ',
    ],
    'capsicum': [
      'క్యాప్సికం',
      'शिमला मिर्च',
      'குண்டுமிளகாய்',
      'ದೊಡ್ಡಿ ಮೆಣಸಿನಕಾಯಿ',
      'കാപ്സികം',
      'भोपळा मिरची',
      'শিমলা মরিচ',
      'શીમળા મરચ',
      'ਸ਼ਿਮਲਾ ਮਿਰਚ',
    ],
    'carrot': [
      'క్యారెట్',
      'गाजर',
      'காரட்',
      'ಕ್ಯಾರೆಟ್',
      'കാരറ്റ്',
      'गाजर',
      'গাজর',
      'ગાજર',
      'ਗਾਜਰ',
    ],
    'cucumber': [
      'దోసకాయ',
      'खीरा',
      'வெள்ளரிக்காய்',
      'ಸೌತೆಕಾಯಿ',
      'വെള്ളിക്കായ്',
      'काकडी',
      'শসা',
      'કાકડી',
      'ਕਾਕੜੀ',
    ],
    'drumstick': [
      'మునగడ',
      'सहजन',
      'முருங்காய்',
      'ನುಗೆಕಾಯಿ',
      'മുരിങ്ങക്കായ്',
      'शेवगा',
      'ড্রামস্টিক',
      'સરગવો',
      'ਸਹਜਣ',
    ],
    'lemon': [
      'నిమ్మకాయ',
      'नींबू',
      'எலுமிச்சை',
      'ನಿಂಬೆಹಣ್ಣು',
      'നാരങ്ങ',
      'लिंबू',
      'লেবু',
      'લીંબુ',
      'ਨਿੰਬੂ',
    ],
    'milk': ['పాలు', 'दूध', 'பால்', 'ಹಾಲು', 'പാൽ', 'दूध', 'দুধ', 'દૂધ', 'ਦੁੱਧ'],
    'curd': [
      'పెరుగు',
      'दही',
      'தயிர்',
      'ಮೊಸರು',
      'തൈര്',
      'दही',
      'দই',
      'દહીં',
      'ਦਹੀਂ',
    ],
    'tea': ['టీ', 'चाय', 'தேநீர்', 'ಚಹಾ', 'ചായ', 'चहा', 'চা', 'ચા', 'ਚਾਹ'],
    'coffee': [
      'కాఫీ',
      'कॉफ़ी',
      'காபி',
      'ಕಾಫಿ',
      'കാപ്പി',
      'कॉफी',
      'কফি',
      'કોફી',
      'ਕੌਫੀ',
    ],
    'wheat': [
      'గోధుమ',
      'गेहूं',
      'கோதுமை',
      'ಗೋಧಿ',
      'ഗോതമ്പ്',
      'गहू',
      'গম',
      'ઘઉં',
      'ਕਣਕ',
    ],
    'flour': [
      'పిండి',
      'आटा',
      'மாவு',
      'ಹಿಟ್ಟು',
      'മാവ്',
      'पीठ',
      'আটা',
      'લોટ',
      'ਆਟਾ',
    ],
    'dal': [
      'పప్పు',
      'दाल',
      'பருப்பு',
      'ಬೇಳೆ',
      'പരിപ്പ്',
      'डाळ',
      'ডাল',
      'દાળ',
      'ਦਾਲ',
    ],
    'onion': [
      'ఉల్లిపాయ',
      'प्याज़',
      'வெங்காயம்',
      'ಈರುಳ್ಳಿ',
      'ഉള്ളി',
      'कांदा',
      'পেঁয়াজ',
      'ડુંગળી',
      'ਪਿਆਜ਼',
    ],
    'potato': [
      'బంగాళాదుంప',
      'आलू',
      'உருளைக்கிழங்கு',
      'ಆಲೂಗಡ್ಡೆ',
      'ഉരുളക്കിഴങ്ങ്',
      'बटाटा',
      'আলু',
      'બટાકા',
      'ਆਲੂ',
    ],
    'tomato': [
      'టమాటా',
      'टमाटर',
      'தக்காளி',
      'ಟೊಮೇಟೊ',
      'തക്കാളി',
      'टोमॅटो',
      'টমেটো',
      'ટામેટા',
      'ਟਮਾਟਰ',
    ],
    'brinjal': [
      'వంకాయ',
      'बैंगन',
      'கத்தரிக்காய்',
      'ಬದನೆಕಾಯಿ',
      'വഴുതന',
      'वांगी',
      'বেগুন',
      'રીંગણ',
      'ਬੈਂਗਣ',
    ],
    'okra': [
      'బెండకాయ',
      'भिंडी',
      'வெண்டைக்காய்',
      'ಬೆಂಡೆಕಾಯಿ',
      'വെണ്ടയ്ക്ക',
      'भेंडी',
      'ঢেঁউশাক',
      'રીંગણ',
      'ਭਿੰਡੀ',
    ],
    'lady finger': [
      'బెండకాయ',
      'भिंडी',
      'வெண்டைக்காய்',
      'ಬೆಂಡೆಕಾಯಿ',
      'വെണ്ടയ്ക്ക',
      'भेंडी',
      'ঢেঁউশাক',
      'રીંગણ',
      'ਭਿੰਡੀ',
    ],
    'ghee': [
      'నెయ్యి',
      'घी',
      'நெய்',
      'ತುಪ್ಪ',
      'നെയ്യ്',
      'तूप',
      'ঘি',
      'ઘી',
      'ਘਿਓ',
    ],
    'butter': [
      'వెన్న',
      'मक्खन',
      'வெண்ணெய்',
      'ಬೆಣ್ಣೆ',
      'വെണ്ണ',
      'लोणी',
      'মাখন',
      'માખણ',
      'ਮੱਖਣ',
    ],
    'bread': [
      'బ్రెడ్',
      'ब्रेड',
      'பிரெட்',
      'ಬ್ರೆಡ್',
      'ബ്രെഡ്',
      'ब्रेड',
      'পাউরুটি',
      'બ્રેડ',
      'ਬ੍ਰੈੱਡ',
    ],
    'biscuit': [
      'బిస్కెట్',
      'बिस्किट',
      'பிஸ்கட்',
      'ಬಿಸ್ಕತ್ತು',
      'ബിസ്കറ്റ്',
      'बिस्किट',
      'বিস্কুট',
      'બિસ્કિટ',
      'ਬਿਸਕੁਟ',
    ],
    'soap': [
      'సబ్బు',
      'साबुन',
      'சோப்பு',
      'ಸೋಪು',
      'സോപ്പ്',
      'साबण',
      'সাবান',
      'સાબુ',
      'ਸਾਬਣ',
    ],
    'water': [
      'నీళ్లు',
      'पानी',
      'தண்ணீர்',
      'ನೀರು',
      'വെള്ളം',
      'पाणी',
      'জল',
      'પાણી',
      'ਪਾਣੀ',
    ],
    'juice': [
      'జ్యూస్',
      'जूस',
      'ஜூஸ்',
      'ಜ್ಯೂಸ್',
      'ജ്യൂസ്',
      'ज्यूस',
      'জুস',
      'જ્યુસ',
      'ਜੂਸ',
    ],
    'paneer': [
      'పనీర్',
      'पनीर',
      'பனீर்',
      'ಪನೀರ್',
      'പനീർ',
      'पनीर',
      'পনির',
      'પનીર',
      'ਪਨੀਰ',
    ],
    'masala': [
      'మసాలా',
      'मसाला',
      'மசாலா',
      'ಮಸಾಲೆ',
      'മസാല',
      'मसाला',
      'মশলা',
      'મસાલો',
      'ਮਸਾਲਾ',
    ],
    'chilli': [
      'మిరపకాయ',
      'मिर्च',
      'மிளகாய்',
      'ಮೆಣಸಿನಕಾಯಿ',
      'മുളക്',
      'मिरची',
      'লঙ্কা',
      'મરચું',
      'ਮਿਰਚ',
    ],
    'turmeric': [
      'పసుపు',
      'हल्दी',
      'மஞ்சள்',
      'ಅರಿಶಿನ',
      'മഞ്ഞൾ',
      'हळद',
      'হলুদ',
      'હળદર',
      'ਹਲਦੀ',
    ],
    'ginger': [
      'అల్లం',
      'अदरक',
      'இஞ்சி',
      'ಶುಂಠಿ',
      'ഇഞ്ചി',
      'आले',
      'আদা',
      'આદુ',
      'ਅਦਰਕ',
    ],
    'garlic': [
      'వెల్లుల్లి',
      'लहसुन',
      'பூண்டு',
      'ಬೆಳ್ಳುಳ್ಳಿ',
      'വെളുത്തുള്ളി',
      'लसूण',
      'রসুন',
      'લસણ',
      'ਲਸਣ',
    ],
    'banana': [
      'అరటిపండు',
      'केला',
      'வாழைப்பழம்',
      'ಬಾಳೆಹಣ್ಣು',
      'വാഴപ്പഴം',
      'केळे',
      'কলা',
      'કેળું',
      'ਕੇਲਾ',
    ],
    'apple': [
      'ఆపిల్',
      'सेब',
      'ஆப்பிள்',
      'ಸೇಬು',
      'ആപ്പിൾ',
      'सफरचंद',
      'আপেল',
      'સફરજन',
      'ਸੇਬ',
    ],
    'coconut': [
      'కొబ్బరి',
      'नारियल',
      'தேங்காய்',
      'ತೆಂಗಿನಕಾಯಿ',
      'തേങ്ങ',
      'नारळ',
      'নারকেল',
      'નાળિયેર',
      'ਨਾਰੀਅਲ',
    ],
    'idli': [
      'ఇడ్లీ',
      'इडली',
      'இட்லி',
      'ಇಡ್ಲಿ',
      'ഇഡ്ഡലി',
      'इडली',
      'ইডলি',
      'ઇડલી',
      'ਇਡਲੀ',
    ],
    'dosa': [
      'దోసె',
      'डोसा',
      'தோசை',
      'ದೋಸೆ',
      'ദോശ',
      'डोसा',
      'ডোসা',
      'ઢોસા',
      'ਡੋਸਾ',
    ],
  };

  /// Exact multi-word product names are resolved before token translation.
  static const Map<String, List<String>> _productPhrases = {
    'bottle gourd': [
      'సొరకాయ',
      'लौकी',
      'சுரைக்காய்',
      'ಸೋರೆಕಾಯಿ',
      'ചുരയ്ക്ക',
      'दुधी भोपळा',
      'লাউ',
      'દૂધી',
      'ਲੌਕੀ',
    ],
    'bottle gourds': [
      'సొరకాయలు',
      'लौकियाँ',
      'சுரைக்காய்கள்',
      'ಸೋರೆಕಾಯಿಗಳು',
      'ചുരയ്ക്കകൾ',
      'दुधी भोपळे',
      'লাউ',
      'દૂધીઓ',
      'ਲੌਕੀਆਂ',
    ],
  };

  /// Spelling variants and plurals that appear in AI / catalogue output.
  static const Map<String, String> _aliases = {
    'eggs': 'egg',
    'biriyani': 'biryani',
    'briyani': 'biryani',
    'biryanis': 'biryani',
    'chilly': 'chilli',
    'chili': 'chilli',
    'chillies': 'chilli',
    'tomatoes': 'tomato',
    'brinjals': 'brinjal',
    'eggplant': 'brinjal',
    'eggplants': 'brinjal',
    'potatoes': 'potato',
    'onions': 'onion',
    'dhal': 'dal',
    'daal': 'dal',
    'dals': 'dal',
    'biscuits': 'biscuit',
    'bananas': 'banana',
    'apples': 'apple',
    'coconuts': 'coconut',
    'idly': 'idli',
    'dosai': 'dosa',
    'atta': 'flour',
    'maida': 'flour',
    'curd': 'curd',
    'yogurt': 'curd',
    'curry': 'masala',
    'dumpa': 'potato',
    'aloo': 'potato',
    'alu': 'potato',
    'bangaladumpa': 'potato',
  };

  /// STT often returns Romanised Telugu/Hindi as a whole phrase.
  static const Map<String, String> _phraseAliases = {
    'bungalow dumpa': 'potato',
    'bangala dumpa': 'potato',
    'bangalore dumpa': 'potato',
    'bungalow potato': 'potato',
    'sunflower oil': 'oil',
  };

  static const Set<String> _skipTokens = {
    'of',
    'and',
    'the',
    'a',
    'an',
    'with',
    'from',
    'bungalow',
    'bangala',
    'bangalore',
  };

  /// Tokens that need no translation (quantities, sizes, units, joiners).
  static final RegExp _keepAsIs = RegExp(
    r'^(?:\d+(?:\.\d+)?(?:kg|g|gm|gms|l|ml|ltr|pc|pcs)?|kg|g|gm|gms|l|ml|ltr|pc|pcs|pack|of|and|&)$',
  );

  /// Translate a live voice transcript for display while preserving its
  /// quantities, units, prices and any other supported tokens.
  ///
  /// If the transcript contains an unknown English product/word, preserve the
  /// original line rather than showing a partially translated preview.
  /// DISPLAY ONLY: this text must never be used as the persisted product name.
  static String liveTypedPreview(String transcript, String languageCode) {
    if (transcript.trim().isEmpty) return transcript;
    return productName(transcript, languageCode) ?? transcript;
  }

  /// Localised display name for a canonical (English) product name, or null
  /// when it cannot be translated completely and reliably. Null means: use the
  /// network translator or show the original.
  ///
  /// DISPLAY ONLY: never store the result.
  static String? productName(String canonical, String languageCode) {
    final lang = _base(languageCode);
    final column = _langs.indexOf(lang);
    if (column < 0) return null;
    final trimmed = canonical.trim();
    if (trimmed.isEmpty) return null;

    final folded = trimmed.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final exactPhrase = _productPhrases[folded];
    if (exactPhrase != null) return exactPhrase[column];
    final phraseKey = _phraseAliases[folded] ?? _aliases[folded];
    if (phraseKey != null) {
      final row = _products[phraseKey];
      if (row != null) return row[column];
    }

    final tokens = folded
        .split(RegExp(r'[\s\-_/(),.]+'))
        .where((t) => t.isNotEmpty && !_skipTokens.contains(t))
        .toList();
    if (tokens.isEmpty) return null;

    final out = <String>[];
    var translated = 0;
    for (final token in tokens) {
      if (_keepAsIs.hasMatch(token)) {
        out.add(token);
        continue;
      }
      final key = _phraseAliases[token] ?? _aliases[token] ?? token;
      final row = _products[key] ?? _products[_stripPlural(key)];
      if (row != null) {
        out.add(row[column]);
        translated++;
        continue;
      }
      // Already in a non-Latin script: leave it as the user wrote it.
      if (!RegExp(r'[a-z]').hasMatch(token)) {
        out.add(token);
        continue;
      }
      return null; // an unknown English word: do not produce a half-translation
    }
    return translated == 0 ? null : out.join(' ');
  }

  static String _stripPlural(String word) =>
      word.length > 3 && word.endsWith('s')
      ? word.substring(0, word.length - 1)
      : word;

  // ───────────────────────────────────────────────────────────────────────────
  // Units
  // ───────────────────────────────────────────────────────────────────────────

  /// Order: te, hi, ta, kn, ml, mr, bn, gu, pa.
  static const Map<String, List<String>> _units = {
    'kg': [
      'కిలో',
      'किलो',
      'கிலோ',
      'ಕಿಲೋ',
      'കിലോ',
      'किलो',
      'কেজি',
      'કિલો',
      'ਕਿਲੋ',
    ],
    'g': [
      'గ్రా',
      'ग्राम',
      'கிராம்',
      'ಗ್ರಾಂ',
      'ഗ്രാം',
      'ग्रॅम',
      'গ্রাম',
      'ગ્રામ',
      'ਗ੍ਰਾਮ',
    ],
    'l': [
      'లీటర్',
      'लीटर',
      'லிட்டர்',
      'ಲೀಟರ್',
      'ലിറ്റർ',
      'लिटर',
      'লিটার',
      'લિટર',
      'ਲੀਟਰ',
    ],
    'ml': [
      'మి.లీ',
      'मि.ली',
      'மி.லி',
      'ಮಿ.ಲೀ',
      'മി.ലി',
      'मि.ली',
      'মি.লি',
      'મિ.લી',
      'ਮਿ.ਲੀ',
    ],
    'pc': ['పీస్', 'पीस', 'துண்டு', 'ಪೀಸ್', 'പീസ്', 'नग', 'পিস', 'નંગ', 'ਪੀस'],
    'pkt': [
      'ప్యాకెట్',
      'पैकेट',
      'பாக்கெட்',
      'ಪ್ಯಾಕೆಟ್',
      'പാക്കറ്റ്',
      'पॅकेट',
      'প্যাকেট',
      'પેકેટ',
      'ਪੈਕੇਟ',
    ],
    'btl': [
      'బాటిల్',
      'बोतल',
      'பாட்டில்',
      'ಬಾಟಲ್',
      'കുപ്പി',
      'बाटली',
      'বোতল',
      'બોટલ',
      'ਬੋਤਲ',
    ],
    'box': [
      'బాక్స్',
      'डिब्बा',
      'பெட்டி',
      'ಬಾಕ್ಸ್',
      'പെട്ടി',
      'बॉक्स',
      'বাক্স',
      'બોક્સ',
      'ਡੱਬਾ',
    ],
    'doz': [
      'డజను',
      'दर्जन',
      'டஜன்',
      'ಡಜನ್',
      'ഡസൻ',
      'डझन',
      'ডজন',
      'ડઝन',
      'ਦਰਜਨ',
    ],
  };

  static const Map<String, String> _unitAliases = {
    'kilo': 'kg',
    'kilos': 'kg',
    'kilogram': 'kg',
    'kilograms': 'kg',
    'gm': 'g',
    'gms': 'g',
    'gram': 'g',
    'grams': 'g',
    'litre': 'l',
    'liter': 'l',
    'litres': 'l',
    'liters': 'l',
    'ltr': 'l',
    'piece': 'pc',
    'pieces': 'pc',
    'pcs': 'pc',
    'nos': 'pc',
    'packet': 'pkt',
    'packets': 'pkt',
    'pack': 'pkt',
    'bottle': 'btl',
    'bottles': 'btl',
    'dozen': 'doz',
  };

  /// Display label for a unit such as `kg` or `pc`. Unknown units, English
  /// and unsupported languages return the unit unchanged.
  static String unit(String unit, String languageCode) {
    final column = _langs.indexOf(_base(languageCode));
    if (column < 0) return unit;
    final lower = unit.trim().toLowerCase();
    final key = _unitAliases[lower] ?? lower;
    final row = _units[key];
    return row == null ? unit : row[column];
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Warnings
  // ───────────────────────────────────────────────────────────────────────────

  /// Localised version of a known voice-billing warning sentence, or null when
  /// the sentence is not one of the known ones (then use the translator).
  ///
  /// The English sentences are produced by the app (voice_billing_assistant);
  /// they are matched here by pattern so the stored/English text and all logic
  /// that compares it stay untouched.
  static String? warning(String english, String languageCode) {
    final lang = _base(languageCode);
    final column = _langs.indexOf(lang);
    if (column < 0) return null;
    final text = english.trim();

    for (final rule in _warningRules) {
      final m = rule.pattern.firstMatch(text);
      if (m == null) continue;
      final template = _warningTemplates[rule.key]![column];
      var name = '';
      var value = '';
      if (rule.nameGroup != null) {
        final raw = m.group(rule.nameGroup!) ?? '';
        name = rule.rawName ? raw : (productName(raw, languageCode) ?? raw);
      }
      if (rule.valueGroup != null) value = m.group(rule.valueGroup!) ?? '';
      return template.replaceAll('{name}', name).replaceAll('{value}', value);
    }
    return null;
  }

  static final List<_WarningRule> _warningRules = [
    _WarningRule(
      RegExp(
        r'^"(.+)" is not in this shop catalogue\. It can be billed as a custom item with no stock deduction; verify its name and price\.$',
      ),
      'custom_priced',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(
        r'^"(.+)" is not in this shop catalogue and no price was detected\.',
      ),
      'custom_noprice',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(
        r'^Please repeat or manually select "(.+)"; I could not safely verify it\.$',
      ),
      'unverified',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(r'^The AI product name "(.+)" conflicts with its catalogue ID\.'),
      'id_unknown',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(r'^The AI returned an unknown catalogue ID for "(.+)"\.'),
      'id_unknown',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(r'^A spoken hundred-scale amount was normalized\.'),
      'scale_normalized',
    ),
    _WarningRule(
      RegExp(r'^Corrected a spoken hundred-scale amount'),
      'scale_normalized',
    ),
    _WarningRule(
      RegExp(r'^Spoken amount "(.+)" was read as (\d+)\. Please verify\.$'),
      'number_repaired',
      nameGroup: 1,
      valueGroup: 2,
      rawName: true,
    ),
    _WarningRule(
      RegExp(r'GROQ_API_KEY|not configured', caseSensitive: false),
      'not_configured',
    ),
    _WarningRule(
      RegExp(
        r'^Groq could not verify|^Groq is unreachable|^Groq voice billing returned',
      ),
      'verify_failed',
    ),
    _WarningRule(
      RegExp(r'^Speech recognition timed out', caseSensitive: false),
      'speech_timeout',
    ),
    _WarningRule(
      RegExp(
        r'^(?:Sarvam speech recognition is busy|Sarvam could not transcribe)',
        caseSensitive: false,
      ),
      'speech_busy',
    ),
    _WarningRule(
      RegExp(
        r'^(?:Voice billing speech recognition is not configured|Sarvam rejected the API key)',
        caseSensitive: false,
      ),
      'not_configured',
    ),
    _WarningRule(
      RegExp(r'^I could not confidently identify bill items\.'),
      'no_items',
    ),
    _WarningRule(RegExp(r'^Voice processing failed\.'), 'processing_failed'),
    _WarningRule(
      RegExp(
        r'^Enter a positive selling price for "(.+)" before adding it to the bill\.$',
      ),
      'need_price',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(
        r'^Review "(.+)" and its price before adding it as a custom bill item\.$',
      ),
      'review_custom',
      nameGroup: 1,
    ),
    _WarningRule(
      RegExp(r'^Custom bill item: no inventory stock will be deducted\.$'),
      'custom_note',
    ),
    _WarningRule(
      RegExp(r'^Price recovered from the normalized spoken amount\.'),
      'price_recovered',
    ),
    _WarningRule(
      RegExp(r'^The product phrase was found in the original speech'),
      'confidence_inferred',
    ),
    _WarningRule(
      RegExp(r'^Quantity was recovered from the spoken number and unit'),
      'quantity_inferred',
    ),
  ];

  /// Order: te, hi, ta, kn, ml, mr, bn, gu, pa.
  static const Map<String, List<String>> _warningTemplates = {
    'custom_priced': [
      '"{name}" మీ దుకాణ కేటలాగ్‌లో లేదు. దీనిని కస్టమ్ వస్తువుగా బిల్ చేస్తాం, స్టాక్ తగ్గదు. పేరు, ధరను తనిఖీ చేయండి.',
      '"{name}" आपकी दुकान की सूची में नहीं है। इसे कस्टम आइटम के रूप में बिल किया जाएगा और स्टॉक कम नहीं होगा। नाम और कीमत जाँचें।',
      '"{name}" உங்கள் கடை பட்டியலில் இல்லை. இது தனிப்பயன் பொருளாக பில் செய்யப்படும்; ஸ்டாக் குறையாது. பெயர், விலையைச் சரிபார்க்கவும்.',
      '"{name}" ನಿಮ್ಮ ಅಂಗಡಿಯ ಪಟ್ಟಿಯಲ್ಲಿ ಇಲ್ಲ. ಇದನ್ನು ಕಸ್ಟಮ್ ವಸ್ತುವಾಗಿ ಬಿಲ್ ಮಾಡಲಾಗುತ್ತದೆ; ಸ್ಟಾಕ್ ಕಡಿಮೆಯಾಗುವುದಿಲ್ಲ. ಹೆಸರು ಮತ್ತು ಬೆಲೆ ಪರಿಶೀಲಿಸಿ.',
      '"{name}" നിങ്ങളുടെ കടയുടെ പട്ടികയിൽ ഇല്ല. ഇത് കസ്റ്റം ഇനമായി ബിൽ ചെയ്യും; സ്റ്റോക്ക് കുറയില്ല. പേരും വിലയും പരിശോധിക്കുക.',
      '"{name}" तुमच्या दुकानाच्या यादीत नाही. हे कस्टम वस्तू म्हणून बिल केले जाईल; स्टॉक कमी होणार नाही. नाव आणि किंमत तपासा.',
      '"{name}" আপনার দোকানের তালিকায় নেই। এটি কাস্টম আইটেম হিসেবে বিল হবে; স্টক কমবে না। নাম ও দাম যাচাই করুন.',
      '"{name}" તમારી દુકાનની યાદીમાં નથી. તેને કસ્ટમ વસ્તુ તરીકે બિલ કરવામાં આવશે; સ્ટોક ઘટશે નહીં. નામ અને કિંમત તપાસો.',
      '"{name}" ਤੁਹਾਡੀ ਦੁਕਾਨ ਦੀ ਸੂਚੀ ਵਿੱਚ ਨਹੀਂ ਹੈ। ਇਹ ਕਸਟਮ ਆਈਟਮ ਵਜੋਂ ਬਿਲ ਹੋਵੇਗੀ; ਸਟਾਕ ਘਟੇਗਾ ਨਹੀਂ। ਨਾਮ ਅਤੇ ਕੀਮਤ ਜਾਂਚੋ.',
    ],
    'custom_noprice': [
      '"{name}" మీ దుకాణ కేటలాగ్‌లో లేదు, ధర కూడా వినిపించలేదు. పేరును తనిఖీ చేసి ధర నమోదు చేయండి. స్టాక్ తగ్గదు.',
      '"{name}" आपकी दुकान की सूची में नहीं है और कीमत सुनाई नहीं दी। नाम जाँचें और कीमत दर्ज करें। स्टॉक कम नहीं होगा।',
      '"{name}" உங்கள் கடை பட்டியலில் இல்லை, விலையும் கேட்கவில்லை. பெயரைச் சரிபார்த்து விலையை உள்ளிடவும். ஸ்டாக் குறையாது.',
      '"{name}" ನಿಮ್ಮ ಅಂಗಡಿಯ ಪಟ್ಟಿಯಲ್ಲಿ ಇಲ್ಲ, ಬೆಲೆಯೂ ಕೇಳಿಸಲಿಲ್ಲ. ಹೆಸರು ಪರಿಶೀಲಿಸಿ ಬೆಲೆ ನಮೂದಿಸಿ. ಸ್ಟಾಕ್ ಕಡಿಮೆಯಾಗುವುದಿಲ್ಲ.',
      '"{name}" നിങ്ങളുടെ കടയുടെ പട്ടികയിൽ ഇല്ല, വിലയും കേട്ടില്ല. പേര് പരിശോധിച്ച് വില നൽകുക. സ്റ്റോക്ക് കുറയില്ല.',
      '"{name}" तुमच्या दुकानाच्या यादीत नाही आणि किंमत ऐकू आली नाही. नाव तपासा आणि किंमत टाका. स्टॉक कमी होणार नाही.',
      '"{name}" আপনার দোকানের তালিকায় নেই এবং দাম শোনা যায়নি। নাম যাচাই করে দাম লিখুন। স্টক কমবে না।',
      '"{name}" તમારી દુકાનની યાદીમાં નથી અને કિંમત સંભળાઈ નથી. નામ તપાસો અને કિંમત દાખલ કરો. સ્ટોક ઘટશે નહીં.',
      '"{name}" ਤੁਹਾਡੀ ਦੁਕਾਨ ਦੀ ਸੂਚੀ ਵਿੱਚ ਨਹੀਂ ਹੈ ਅਤੇ ਕੀਮਤ ਸੁਣੀ ਨਹੀਂ ਗਈ। ਨਾਮ ਤੇ ਕੀਮਤ ਦਾਖਲ ਕਰੋ। ਸਟਾਕ ਘਟੇਗਾ ਨਹੀਂ।',
    ],
    'unverified': [
      '"{name}" నుడిగా లేదా మానవీయంగా ఎంపిక చేయండి; నేను సురక్షితంగా ధృవీకరించలేను.',
      '"{name}" को दोहराएं या मैन्युअली चुनें; मैं इसे सुरक्षित रूप से सत्यापित नहीं कर पाया.',
      '"{name}" மீண்டும் அல்லது கையால் தேர்ந்தெடுங்கள்; நான் அதை பாதுகாப்பாக சரிபார்க்க முடியவில்லை.',
      '"{name}" ಅನ್ನು ಪುನಹ ಮಾತಿಸಿ ಆಯ್ಕೆ ಮಾಡಿ; ನಾನು ಅದನ್ನು ಸುರಕ್ಷಿತವಾಗಿ ಪರಿಶೀಲಿಸಲಿಲ್ಲ.',
      '"{name}" പുനഃ പറഞ്ഞെടുത്തുക �അല്ലെങ്കിൽ �തിരഞ്ഞെടുക്കുക; ഞാൻ അതിനെ �സുരക്ഷിതമായി �തിരിച്ചില്ല.',
      '"{name}" पुन्हा बोला किंवा मॅन्युअली निवडा; मी ते सुरक्षितपणे सत्यापित करू शकलो नाही.',
      '"{name}" আবার বলুন অথবা ম্যানুযলি নির্বাচন করুন; আমি এটি নিরাপদভাবে যাচাই করতে পারিনি.',
      '"{name}" ફરી બોલો અથવા માન્યુઅલી પસંદ કરો; હું તેને સુરક્ષિતપણે ચકાસી શકું નથી.',
      '"{name}" ਦੁਬਾਰਾ ਬੋਲੋ ਜਾਂ ਮੈਨੁਅਲੀ ਚੁਣੋ; ਮੈਂ ਇਸਨੂੰ ਸੁਰੱਖਤ ਤੌਰ ਤੇ ਨਹੀਂ ਕਰ ਸਕਿਆ.',
    ],
    'id_unknown': [
      'AI ఉత్పత్తి పేరు "{name}" దానా కేటలాగ్ IDతో విభేదం ఉంది. దయచేసి సరైన అంశాన్ని ఎంపిక చేయండి.',
      'AI उत्पाद का नाम "{name}" उसकी कैटलॉग ID से भिन्न है। कृपया सही आइटम चुनें.',
      'AI பொருள் பெயர் "{name}" அதன் கேடலாக் ID உடன் முரண்பாடு உள்ளது. தயவுசெய்த உருப்பத்தைத் தேர்ந்தெடுங்கள்.',
      'AI ಉತ್ಪನ್ನದ ಹೆಸರು "{name}" ಅದರ ಕ್ಯಾಟಲಾಗ್ ID ಮತ್ತೆ ಭಿನ್ನವಾಗಿದೆ. ದಯವಿಟ್ಟು ಸರಿಯಾದ ಐಟಮ್ ಆಯ್ಕೆ ಮಾಡಿ.',
      'AI ഉല്പന്നത്തിന്റെ പേര് "{name}" അതിന്റെ കാറ്റലോഗ് ID അല്ലാം വ്യത്യാസമുള്ളത്. �ദയവാടെ �ശരിയായ ഇനമായി തിരഞ്ഞെടുക്കുക.',
      'AI उत्पादाचे नाव "{name}" त्याच्या कॅटलॉग ID शी वेगळे आहेत. कृपया योग्य वस्तू निवडा.',
      'AI পণ্যের নাম "{name}" এর ক্যাটালগ আইডির সাথে পার্থক্য হয়। দয়া করে সঠিক আইটেম নির্বাচন করুন.',
      'AI ઉત્પાદનું નામ "{name}" તેના કેટલોગ ID સાથે અલગ છે. કૃપયા કરી સાચુ વસ્તુ પસંદ કરો.',
      'AI ਉਤਪਾਦ ਦਾ ਨਾਮ "{name}" ਉਸਦੇ ਕੈਟਲਾਗ ID ਨਾਲ ਵੱਖ ਹੈ। ਕਿਰਪਾ ਕਰੋ ਸਹੀ ਚੀਜ਼ ਚੁਣੋ.',
    ],
    'scale_normalized': [
      'చెప్పబడిన వందర స్కేల్ మొత్తం సరిచేయబడింది.',
      'बोली गई सौ-गुणा राशि को सामान्य किया गया.',
      'பேச்ச வெளிப்பட்ட நூறு அளவு சரிசெய்யப்பட்டது.',
      'ಹೇಳವಾದ ನೂರು-ಅಂಶವನ್ನು ಸಾಧಾರಣೀಕರಲಾಗಿದೆ.',
      'പറഞ്ഞെടുത്ത �നൂറ്-അംശം സാധാരണപ്പെടുത്തി.',
      'बोललेली शंभराची रक्कम सामान्य केली गेली.',
      'বলা শতকরা পরিমাণ সমন্যকরণ করা হয়েছে.',
      'બોલેલી શતકરા રકમ સામાન્ય કરવામાં આવ્યુ.',
      'ਬੋਲੀ ਗਈ ਸੌ ਗੁਣਾ ਰਕਮ ਸਧਾਰਨ ਕੀਤੀ ਗਈ.',
    ],
    'number_repaired': [
      'చెప్పబడిన మొత్తం "{name}" {value}గా చదిరింది. దయచేసి నిర్ధారించండి.',
      'बोली गई राशि "{name}" को {value} के रूप में पढ़ा गया। कृपया जाँचें।',
      'பேச்ச எண் "{name}" {value} ஆக படித்தெடுக்கப்பட்டது. சரிபார்க்கவும்.',
      'ಹೇಳವಾದ ಸಂಖ್ಯೆ "{name}" ಅನ್ನು {value} ಎಂದು ಓದಿಸಲಾಗಿದೆ. ಪರಿಶೀಲಿಸಿ.',
      'പറഞ്ഞെടുത്ത �സംഖ്യ "{name}" {value} ആയി �വായിച്ചു. �പരിശോധിക്കുക.',
      'बोललेली रक्कम "{name}" {value} म्हणून वाचले गेले. तपासा.',
      'বলা সংখ্যা "{name}" {value} হিসেবে পড়েছে। যাচাই করুন.',
      'બોલેલી રકમ "{name}" {value} તરીકે વાંચી. તપાસો.',
      'ਬੋਲੀ ਗਈ ਰਕਮ "{name}" {value} ਵਜੋਂ ਪੜ੍ਹਿਆ ਗਿਆ। ਜਾਂਚੋ.',
    ],
    'not_configured': [
      'AI వాయిస్ సేవను కాన్ఫిగర్ చేయలేదు.',
      'AI वॉइस सेवा कॉन्फ़िगर नहीं है.',
      'AI குரல் சேவை அமைக்கப்படவில்லை.',
      'AI ಧ್ವನಿ ಸೇವೆ ಹೊಂದಿಸಲಾಗಿಲ್ಲ.',
      'AI ശബ്ദ സേവനം ക്രമീകരിച്ചിട്ടില്ല.',
      'AI व्हॉइस सेवा कॉन्फिगर केलेली नाही.',
      'AI ভয়েস পরিষেবা কনফিগার করা হয়নি.',
      'AI વૉઇસ સેવા ગોઠવેલી નથી.',
      'AI ਵੌਇਸ ਸੇਵਾ ਕੌਂਫਿਗਰ ਨਹੀਂ ਹੈ.',
    ],
    'verify_failed': [
      'AI వాయిస్ సేవ ఈ అభ్యర్థనను ధృవీకరించలేకపోయింది లేదా అందుబాటులో లేదు.',
      'AI वॉइस सेवा इस अनुरोध की पुष्टि नहीं कर सकी या उपलब्ध नहीं है।',
      'AI குரல் சேவையால் இந்தக் கோரிக்கையைச் சரிபார்க்க முடியவில்லை அல்லது சேவை கிடைக்கவில்லை.',
      'AI ಧ್ವನಿ ಸೇವೆಗೆ ಈ ವಿನಂತಿಯನ್ನು ಪರಿಶೀಲಿಸಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ ಅಥವಾ ಸೇವೆ ಲಭ್ಯವಿಲ್ಲ.',
      'AI ശബ്ദ സേവനത്തിന് ഈ അഭ്യർത്ഥന പരിശോധിക്കാനായില്ല അല്ലെങ്കിൽ സേവനം ലഭ്യമല്ല.',
      'AI व्हॉइस सेवेला ही विनंती तपासता आली नाही किंवा सेवा उपलब्ध नाही.',
      'AI ভয়েস পরিষেবা এই অনুরোধ যাচাই করতে পারেনি বা পরিষেবাটি উপলব্ধ নেই।',
      'AI વૉઇસ સેવા આ વિનંતીની ચકાસણી કરી શકી નથી અથવા સેવા ઉપલબ્ધ નથી.',
      'AI ਵੌਇਸ ਸੇਵਾ ਇਸ ਬੇਨਤੀ ਦੀ ਜਾਂਚ ਨਹੀਂ ਕਰ ਸਕੀ ਜਾਂ ਸੇਵਾ ਉਪਲਬਧ ਨਹੀਂ ਹੈ।',
    ],
    'speech_timeout': [
      'వాయిస్ గుర్తింపు సమయం ముగిసింది. దయచేసి చిన్న వాక్యంగా మళ్లీ రికార్డ్ చేయండి.',
      'आवाज़ पहचान का समय समाप्त हो गया। कृपया छोटा वाक्य रिकॉर्ड करके फिर कोशिश करें।',
      'குரல் அறிதல் நேரம் முடிந்தது. குறுகிய வாக்கியமாக மீண்டும் பதிவு செய்யவும்.',
      'ಧ್ವನಿ ಗುರುತಿಸುವಿಕೆಯ ಸಮಯ ಮುಗಿದಿದೆ. ದಯವಿಟ್ಟು ಚಿಕ್ಕ ವಾಕ್ಯವನ್ನು ಮತ್ತೆ ರೆಕಾರ್ಡ್ ಮಾಡಿ.',
      'ശബ്ദ തിരിച്ചറിയലിന്റെ സമയം കഴിഞ്ഞു. ചെറിയ വാചകം വീണ്ടും റെക്കോർഡ് ചെയ്യുക.',
      'आवाज ओळखण्याची वेळ संपली. कृपया लहान वाक्य पुन्हा रेकॉर्ड करा.',
      'ভয়েস শনাক্তকরণের সময় শেষ হয়েছে। ছোট বাক্য রেকর্ড করে আবার চেষ্টা করুন।',
      'વૉઇસ ઓળખવાનો સમય પૂરો થયો. કૃપા કરીને ટૂંકું વાક્ય ફરી રેકોર્ડ કરો.',
      'ਆਵਾਜ਼ ਪਛਾਣ ਦਾ ਸਮਾਂ ਮੁੱਕ ਗਿਆ। ਕਿਰਪਾ ਕਰਕੇ ਛੋਟਾ ਵਾਕ ਮੁੜ ਰਿਕਾਰਡ ਕਰੋ।',
    ],
    'speech_busy': [
      'వాయిస్ గుర్తింపు సేవ ప్రస్తుతం బిజీగా ఉంది. కొద్దిసేపటి తర్వాత మళ్లీ ప్రయత్నించండి.',
      'आवाज़ पहचान सेवा अभी व्यस्त है। कृपया थोड़ी देर बाद फिर कोशिश करें।',
      'குரல் அறிதல் சேவை தற்போது பிஸியாக உள்ளது. சிறிது நேரம் கழித்து மீண்டும் முயற்சிக்கவும்.',
      'ಧ್ವನಿ ಗುರುತಿಸುವಿಕೆ ಸೇವೆ ಈಗ ಕಾರ್ಯನಿರತವಾಗಿದೆ. ಸ್ವಲ್ಪ ಸಮಯದ ನಂತರ ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.',
      'ശബ്ദ തിരിച്ചറിയൽ സേവനം ഇപ്പോൾ തിരക്കിലാണ്. കുറച്ച് കഴിഞ്ഞ് വീണ്ടും ശ്രമിക്കുക.',
      'आवाज ओळख सेवा सध्या व्यस्त आहे. थोड्या वेळाने पुन्हा प्रयत्न करा.',
      'ভয়েস শনাক্তকরণ পরিষেবা এখন ব্যস্ত। কিছুক্ষণ পরে আবার চেষ্টা করুন।',
      'વૉઇસ ઓળખ સેવા હાલમાં વ્યસ્ત છે. થોડી વાર પછી ફરી પ્રયાસ કરો.',
      'ਆਵਾਜ਼ ਪਛਾਣ ਸੇਵਾ ਇਸ ਵੇਲੇ ਰੁੱਝੀ ਹੋਈ ਹੈ। ਕੁਝ ਦੇਰ ਬਾਅਦ ਦੁਬਾਰਾ ਕੋਸ਼ਿਸ਼ ਕਰੋ।',
    ],
    'no_items': [
      'నేను విశ్వసనీయంగా బిల్ అంశాలను గుర్తించలేను.',
      'मैं विश्वासपूर्वक रूप से कोई बिल आइटम पहचान नहीं कर पाया.',
      'நான் நம்பகமாக பில் உருப்பங்களை அடையாளவில்லை.',
      'ನಾನು ವಿಶ್ವಾಸನೀಯವಾಗಿ ಯಾವುದು ಬಿಲ್ ಐಟಮ್ ಗುರುತಿಸಲಿಲ್ಲ.',
      'ഞാൻ �വിശ്വാസനീയമായി �ഒരു �ബില്ലിനമായിപ്പെടുത്തില്ല.',
      'मी विश्वासपूर्वकरीत्या कोणताही बिल आइटम ओळखू शकलो नाही.',
      'আমি নিশ্চিতভাবে কোনো বিল আইটেম চিনতে পারিনি.',
      'હું વિશ્વાસપૂર્વક રીતે કોઈ બિલ આઇટમ ઓળખી શક્યું નથી.',
      'ਮੈਂ ਕੋਈ ਬਿਲ ਆਈਟਮ ਨਿਸ਼ਚਿਤ ਤੌਰ ਨਹੀਂ ਪਛਾਣ ਸਕਿਆ.',
    ],
    'processing_failed': [
      'వాయిస్ ప్రాసెసింగ్ విఫలమైంది.',
      'वॉइस प्रोसेसिंग विफल रही.',
      'குரல் செயலாக்கம் தோல்வு.',
      'ಧ್ವನಿ ಪ್ರಕ್ರಿಯೆ ವಿಫಲವಾಗಿದೆ.',
      'ശബ്ദ പ്രോസസിംഗ് �പരാജയപ്പെട്ടു.',
      'वॉइस प्रोसेसिंग अयशी राही.',
      'ভয়েস প্রসেসিংগ ব্যর্থ হয়েছে.',
      'અવાજ પ્રોસેસિંગ નિષ્ફળ.',
      'ਆਵਾਜ਼ ਪ੍ਰੋਸੈਸਿੰਗ ਅਸਫਲ ਰਹੀ.',
    ],
    'need_price': [
      '"{name}" ను బిల్‌లో జోడే ముందు ధనాత్మకమైన అమ్మక ధరను నమోదు చేయండి.',
      '"{name}" को बिल में जोड़ने से पहले एक धनात्मक विक्रय मूल्य दर्ज करें.',
      '"{name}" ஐப் பில்லில் சேர்க்க முன் நேர்மானமான விற்பந்த விலையை உள்ளிடவும்.',
      '"{name}" ಅನ್ನು ಬಿಲ್‌ಗೆ ಸೇರಿಸುವ ಮೊದಲು ಧನಾತ್ಮಕ ವಿಕ್ರಯ ಬೆಲೆ ನಮೂದಿಸಿ.',
      '"{name}" ബില്ലിൽ �ചേർക്കുന്ന �മുന്ന �ധനാത്മകമായ �വില �നൽകുക.',
      '"{name}" बिल में जोड़ने से पहले एक धनात्मक विक्रय मूल्य दर्ज करें.',
      '"{name}" বিলে যোগ করার আগে একটি ধনাত্মক বিক্রি মূল্য লিখুন.',
      '"{name}" બિલમાં ઉમેરવા પહેલાં ધનાત્મક વેચન મૂલ્ય દાખલ કરો.',
      '"{name}" ਬਿਲ ਵਿੱਚ ਜੋੜਨ ਤੋਂ ਪਹਿਲਾਂ ਇੱਕ ਧਨਾਤਮਕ ਵਿਕਰੀ ਮੁੱਲ ਦਾਖਲ ਕਰੋ.',
    ],
    'review_custom': [
      '"{name}" మరియు దామను సమీక్షించి దానా కస్టమ్ బిల్ అంశాగా జోడండి.',
      '"{name}" और उसकी कीमत की समीक्षा करें, फिर उसे कस्टम बिल आइटम के रूप में जोड़ें.',
      '"{name}" மற்றும் அதன் விலையை சரிபார்த்து, அதை தனிப்பயன் பில் உருப்பமாக சேர்க்கவும்.',
      '"{name}" ಅದರ ಬೆಲೆಯನ್ನು ಪರಿಶೀಲಿಸಿ, ನಂತರ ಅದನ್ನು ಕಸ್ಟಮ್ ಬಿಲ್ ಐಟಂ ಆಗಾ ಸೇರಿಸಿ.',
      '"{name}" �അതിന്റെ �വിലയും �പരിശോധിച്ച്, അതിനെ �കസ്റ്റം �ബിൽ �ഇനമായിമായി �ചേർക്കുക.',
      '"{name}" आणि त्याची कीमत की समीक्षा करा, त्यानंतर त्याला कस्टम बिल आइटम म्हणून जोडा.',
      '"{name}" এবং তার মূল্য যাচাই করে, তারপর এটি কাস্টম বিল আইটেম হিসেবে যোগ করুন.',
      '"{name}" અને તેની ચંકાસો, પછી તેને કસ્ટમ બિલ આઇટમ તરીકે ઉમેરો.',
      '"{name}" ਅਤੇ ਉਸਦੀ ਕੀਮਤ ਦੀ ਸਮੀਖਿਆ, ਫਿਰ ਉਸਨੂ ਕਸਟਮ ਬਿਲ ਆਈਟਮ ਵਜੋਂ ਜੋੜੋ.',
    ],
    'custom_note': [
      'కస్టమ్ బిల్ అంశం: ఇన్వెంటరీ స్టాక్ తగ్గదు.',
      'कस्टम बिल आइटम: इन्वेंटरी स्टॉक कम नहीं होगा.',
      'தனிப்பயன் பில் உருப்பம்: இன்வென்டரி ஸ்டாக் குறையாது.',
      'ಕಸ್ಟಮ್ ಬಿಲ್ ಐಟಂ: ಇನ್ವೆಂಟರಿ ಸ್ಟಾಕ್ ಕಡಿಮೆಯಾಗುವುದಿಲ್ಲ.',
      'കസ്റ്റം �ബിൽ �ഇനം: �ഇൻവെൻററി �സ്റ്റോക്ക് �കുറയില്ല.',
      'कस्टम बिल आइटम: इन्वेंटरी स्टॉक कम होणार नाही.',
      'কাস্টম বিল আইটেম: ইনভেন্টরি স্টক কমবে না.',
      'કસ્ટમ બિલ આઇટમ: ઇન્વેન્ટરી સ્ટોક ઘટતુ નથી.',
      'ਕਸਟਮ ਬਿਲ ਆਈਟਮ: ਇਨਵੈਨਟਰੀ ਸਟਾਕ ਘਟਦਾ ਨਹੀਂ.',
    ],
    'price_recovered': [
      'మాట్లు చెప్పబడిన మొత్తం నుండి ధర తిరిగింది.',
      'बोली गई राशि से मूल्य पुनर प्राप्त हुआ.',
      'பேச்ச எண் மூலம் விலை மீட்டெடுக்கப்பட்டது.',
      'ಹೇಳವಾದ ಮೊತ್ತದಿಂದ ಬೆಲೆ ಮರುಳಿಸಲಾಗಿದೆ.',
      'സംസാരിച്ച �അളവിൽ �നിന്നും �വില �ലഭിച്ചു.',
      'बोली गई राशि से मूल्य मिळा.',
      'বলা পরিমাণ থেকে দাম পুনরুদ্ধার করা হয়েছে.',
      'બોલેલી રકમથી કિંમત મળી.',
      'ਬੋਲੀ ਗਈ ਰਕਮ ਤੋਂ ਕੀਮਤ ਮਿਲੀ.',
    ],
    'confidence_inferred': [
      'ఉత్పన్న పదబంధం అసలు ప్రసంగంలో కనుగొన్నది, కానీ కాన్ఫిడెన్స్ స్కోర్ తక్కువ లేదు లేదు.',
      'उत्पाद वाक्य मूल भाषण में मिला, लेकिन AI विश्वास स्कोर गायब या था। सत्यापित करें.',
      'பேச்ச சொல் வார்த்தையில் காணப்பட்டது, ஆனால் AI நம்பகம் குறைவாக் இல்லை. சரிபார்க்கவும்.',
      'ಉತ್ಪನ್ನ ಪದವನ್ನವನ್ನು ಮೂಲ ಭಾಷೆಯಲಿ ಕಂಡುಕೊಂಡಿದೆ, ಆದರೆ AI ವಿಶ್ವಾಸ ಸ್ಕೋರ್ ಕಡಿಮೆಯಾಗಿತ್ತು. ಪರಿಶೀಲಿಸಿ.',
      'ഉല്പന്ന �വാക്യം �യഥാർത്തിൽ �കണ്ടെട്ടു, �എന്നിലും AI �വിശ്വാസ �സ്കോർ �കുറഞ്ഞു. �പരിശോധിക്കുക.',
      'उत्पाद शब्द मूळ भाषण में सापडला, पण AI विश्वास स्कोर खूब था. सत्यापित करा.',
      'মূল ভাষায় উত্পাদ শব্দ পাওয় গেছে, কিন্তু AI কনফিডেন্স স্কোর কম ছিল। যাচাই করুন.',
      'મૂળ ભાષામાં ઉત્પાદ શબ્દ મળ્યો, પણ AI વિશ્વાસ સ્કોર ઓછો હતો. ચકાસો.',
      'ਮੂਲ ਭਾਸ਼ਾ ਵਿੱਚ ਉਤਪਾਦ ਸ਼ਬਦ ਮਿਲਿਆ, ਪਰ AI ਵਿਸ਼ਵਾਸ ਸਕੋਰ ਘੱਟ ਸੀ.',
    ],
    'quantity_inferred': [
      'చెప్పబడిన సంఖ్య, యూనిట్ నుండి మొత్తం స్వీకరింది. బిల్ చేయే ముందు ధృవీకరించండి.',
      'बोली गई संख्या और इकाई से मात्रा पुनर्प्राप्त की गई। बिल करने से पहले सत्यापित करें.',
      'பேச்ச எண், அலகுவிலிருந்து அளவை மீட்டெடுக்கப்பட்டது. விற்பனைச் செய்யும் முன் சரிபார்க்கவும்.',
      'ಹೇಳವಾದ ಸಂಖ್ಯೆ ಮತ್ತು ಘಟಕದಿಂದ ಪ್ರಮಾಣವನ್ನು ಮರುಳಿಸಲಾಗಿದೆ. ಬಿಲ್ ಮಾಡುವ ಮೊದಲು ಪರಿಶೀಲಿಸಿ.',
      'സംസാരിച്ച �അളവിൽ �നിന്നും �അളവിൽ �മൊത്തം �വീണ്ടെടുത്തി. �വിൽപന �ചെയ്യുന്നു �മുന്നെ �പരിശോധിക്കുക.',
      'बोली गई संख्या आणि एकाईपासून मात्रा मिळवली. बिल करण्यापूर्व सत्यापित करा.',
      'বলা সংখ্যা এবং একক থেকে পরিমাণ পুনরুদ্ধার করা হয়েছে। বিল করার আগে যাচাই করুন.',
      'બોલેલી સંખ્યા અને એકાઈથી પ્રમાણ મળવામાં આવ્યુ. બિલ કરતા પહેલાં ચકાસો.',
      'ਬੋਲੀ ਗਈ ਗਿਣਤੀ ਅਤੇ ਇਕਾਈ ਤੋਂ ਮਾਤਰਾ ਵਾਪਸ ਕੀਤੀ ਗਈ। ਬਿਲ ਕਰਨ ਤੋਂ ਪਹਿਲਾਂ ਜਾਂਚੋ.',
    ],
  };
}

class _WarningRule {
  final RegExp pattern;
  final String key;
  final int? nameGroup;
  final int? valueGroup;
  final bool rawName;

  const _WarningRule(
    this.pattern,
    this.key, {
    this.nameGroup,
    this.valueGroup,
    this.rawName = false,
  });
}
