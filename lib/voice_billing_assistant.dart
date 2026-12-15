import 'live_translated_text.dart';
import 'localization.dart';
import 'indic_number_repair.dart';
import 'voice_billing_display.dart';
import 'voice_billing_localization.dart';
import 'spoken_language_typewriter.dart';
import 'app_motion.dart';
import 'widgets/offline_first_text.dart';
import 'widgets/live_ai_voice_indicator.dart';
import 'guided_dictation_overlay.dart';
import 'product_sale_validator.dart';
import 'visual_widgets.dart';
// =============================================================================
// voice_billing_assistant.dart  —  V3 MULTI-LANGUAGE AI VOICE BILLING
// =============================================================================
// WHAT'S NEW vs V1:
//  • 10 Indian languages: English, Hindi, Tamil, Telugu, Kannada, Malayalam,
//    Marathi, Bengali, Gujarati, Punjabi
//  • Language-aware NLP parser: number words in each language
//  • Hinglish/mixed-language support (most real-world usage)
//  • Confidence score per parsed item (shows ⚠️ if low confidence)
//  • Inline item editing before confirming
//  • Auto-detect language from transcript
//  • Continuous listening mode (tap to stop vs auto-stop)
//  • Unit normalizer: "kilo" / "किलो" / "கிலோ" → "kg"
//  • Retry partial failures without re-recording
// =============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart' as audio;
import 'utils/free_translator_service.dart';
import 'api_client.dart';
import 'audio_level_gate.dart';

import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:google_fonts/google_fonts.dart';

import 'phonetic_normalizer.dart';
import 'roman_indian_voice_normalizer.dart';
import 'voice_nlp_engine.dart';
import 'voice_item_confirmation.dart';
import 'voice_feedback_learning_service.dart';
import 'language_detection_visualizer.dart';
import 'stt_accuracy_config.dart';
import 'speech_locale_policy.dart';
import 'voice_billing_price_policy.dart';
import 'voice_billing_safety_policy.dart';

// ─── Language Config ──────────────────────────────────────────────────────────

class _LangConfig {
  final String code; // BCP-47 locale for STT
  final String label; // Display name
  final String flag;
  final Map<String, num>
  numberWords; // Changed to num to support decimals (0.5, 1.5, etc)
  final List<String> unitWords; // words meaning "kg / litre / piece"
  final List<String> priceWords; // words meaning "rupees / price"
  final String separator; // word that separates items in this language

  const _LangConfig({
    required this.code,
    required this.label,
    required this.flag,
    required this.numberWords,
    required this.unitWords,
    required this.priceWords,
    this.separator = ',',
  });
}

const _languages = <_LangConfig>[
  _LangConfig(
    code: 'en-IN',
    label: 'English',
    flag: '🇮🇳',
    numberWords: {
      'zero': 0,
      'one': 1,
      'two': 2,
      'three': 3,
      'four': 4,
      'five': 5,
      'six': 6,
      'seven': 7,
      'eight': 8,
      'nine': 9,
      'ten': 10,
      'eleven': 11,
      'twelve': 12,
      'thirteen': 13,
      'fourteen': 14,
      'fifteen': 15,
      'sixteen': 16,
      'seventeen': 17,
      'eighteen': 18,
      'nineteen': 19,
      'twenty': 20,
      'thirty': 30,
      'forty': 40,
      'fifty': 50,
      'sixty': 60,
      'seventy': 70,
      'eighty': 80,
      'ninety': 90,
      'hundred': 100,
      'thousand': 1000,
      'half': 0.5,
      'quarter': 0.25,
      'third': 0.33,
      'one-point-five': 1.5,
    },
    unitWords: [
      'kg',
      'kilo',
      'kilogram',
      'kilograms',
      'gm',
      'gram',
      'grams',
      'litre',
      'liter',
      'ltr',
      'ml',
      'millilitre',
      'milliliter',
      'piece',
      'pieces',
      'pcs',
      'pc',
      'packet',
      'pkt',
      'pack',
      'packs',
      'dozen',
      'doz',
      'box',
      'boxes',
      'bottle',
      'bottles',
      'btl',
      'jar',
      'tin',
      'bag',
      'sachet',
      'pouch',
      'tube',
    ],
    priceWords: [
      'rupees',
      'rupee',
      'rs',
      'bucks',
      'price',
      'cost',
      'per',
      'each',
    ],
  ),
  _LangConfig(
    code: 'hi-IN',
    label: 'हिंदी',
    flag: '🕉️',
    numberWords: {
      'शून्य': 0,
      'एक': 1,
      'दो': 2,
      'तीन': 3,
      'चार': 4,
      'पाँच': 5,
      'पांच': 5,
      'छह': 6,
      'छः': 6,
      'सात': 7,
      'आठ': 8,
      'नौ': 9,
      'दस': 10,
      'ग्यारह': 11,
      'बारह': 12,
      'तेरह': 13,
      'चौदह': 14,
      'पन्द्रह': 15,
      'सोलह': 16,
      'सत्रह': 17,
      'अठारह': 18,
      'उन्नीस': 19,
      'बीस': 20,
      'तीस': 30,
      'चालीस': 40,
      'पचास': 50,
      'साठ': 60,
      'सत्तर': 70,
      'अस्सी': 80,
      'नब्बे': 90,
      'सौ': 100,
      'हजार': 1000,
      'आधा': 0.5,
      'डेढ़': 1.5,
      'सवा': 1.25,
      'साढ़े': 2.5,
    },
    unitWords: [
      'किलो',
      'किलोग्राम',
      'ग्राम',
      'लीटर',
      'लिटर',
      'मिली',
      'मिलीलीटर',
      'पीस',
      'पीस',
      'पैकेट',
      'पाकीट',
      'डब्बा',
      'बोतल',
      'जार',
      'बैग',
      'साचे',
      'पाउच',
      'ट्यूब',
      'दर्जन',
      'डिब्बा',
      'kg',
      'gm',
    ],
    priceWords: ['रुपये', 'रुपए', 'रूपए', 'का', 'की', 'के', 'दाम', 'कीमत'],
    separator: 'और|तथा|एवं',
  ),
  _LangConfig(
    code: 'ta-IN',
    label: 'தமிழ்',
    flag: '🌺',
    numberWords: {
      'பூஜ்ஜியம்': 0,
      'ஒன்று': 1,
      'இரண்டு': 2,
      'மூன்று': 3,
      'நான்கு': 4,
      'ஐந்து': 5,
      'ஆறு': 6,
      'ஏழு': 7,
      'எட்டு': 8,
      'ஒன்பது': 9,
      'பத்து': 10,
      'பதினொன்று': 11,
      'பனிரண்டு': 12,
      'பதிமூன்று': 13,
      'பதிநான்கு': 14,
      'பதிநைந்து': 15,
      'பதினாறு': 16,
      'பதினேழு': 17,
      'பதினெட்டு': 18,
      'பத்தொன்பது': 19,
      'இருபது': 20,
      'முப்பது': 30,
      'நாற்பது': 40,
      'ஐம்பது': 50,
      'அரைக்கிலோ': 0.5,
      'ஒன்றரை': 1.5,
    },
    unitWords: [
      'கிலோ',
      'கிராம்',
      'லிட்டர்',
      'மி.லி',
      'பாக்கெட்',
      'பீஸ்',
      'பீசு',
      'ப்ரின்ச்',
      'பெட்டி',
      'பாட்டில்',
      'சாசை',
      'பௌச்',
      'டூப்',
      'டசன்',
      'kg',
      'gm',
    ],
    priceWords: ['ரூபாய்', 'ரூ', 'விலை', 'விலையுள்ள', 'தொகை'],
    separator: ',|மற்றும்|மற்றுமா',
  ),
  _LangConfig(
    code: 'te-IN',
    label: 'తెలుగు',
    flag: '🌸',
    numberWords: {
      'సున్న': 0,
      'ఒకటి': 1,
      'రెండు': 2,
      'మూడు': 3,
      'నాలుగు': 4,
      'ఐదు': 5,
      'ఆరు': 6,
      'ఏడు': 7,
      'ఎనిమిది': 8,
      'తొమ్మిది': 9,
      'పది': 10,
      'పదకొండు': 11,
      'పన్నెండు': 12,
      'పదమూడు': 13,
      'పదనాలుగు': 14,
      'పదిహేను': 15,
      'పదహారు': 16,
      'పదిఏడు': 17,
      'పది ఎనిమిది': 18,
      'పందొమ్మిది': 19,
      'ఇరవై': 20,
      'ముప్పై': 30,
      'నలభై': 40,
      'యాభై': 50,
      'అరకిలో': 0.5,
    },
    unitWords: [
      'కిలో',
      'గ్రాము',
      'లీటర్',
      'మిల్లీలీటర్',
      'ప్యాకెట్',
      'పీస్',
      'ముక్క',
      'పెట్టె',
      'సీసా',
      'జార్',
      'బ్యాగ్',
      'సాచె',
      'పౌచ్',
      'ట్యూబ్',
      'డజను',
      'kg',
    ],
    priceWords: ['రూపాయలు', 'రూ', 'ధర', 'ఖర్చు', 'ఖరీదు'],
    separator: ',|మరియు|াదలా',
  ),
  _LangConfig(
    code: 'kn-IN',
    label: 'ಕನ್ನಡ',
    flag: '🌻',
    numberWords: {
      'ಶೂನ್ಯ': 0,
      'ಒಂದು': 1,
      'ಎರಡು': 2,
      'ಮೂರು': 3,
      'ನಾಲ್ಕು': 4,
      'ಐದು': 5,
      'ಆರು': 6,
      'ಏಳು': 7,
      'ಎಂಟು': 8,
      'ಒಂಬತ್ತು': 9,
      'ಹತ್ತು': 10,
      'ಹನ್ನೊಂದು': 11,
      'ಹನ್ನೆರಡು': 12,
      'ಹದಿಮೂರು': 13,
      'ಹದಿನಾಲ್ಕು': 14,
      'ಹದಿಐದು': 15,
      'ಹದಿನಾರು': 16,
      'ಹದಿನೇಳು': 17,
      'ಹದಿನೆಂಟು': 18,
      'ಹದಿಒಂಬತ್ತು': 19,
      'ಇಪ್ಪತ್ತು': 20,
      'ಮೂವತ್ತು': 30,
      'ನಲವತ್ತು': 40,
      'ಐವತ್ತು': 50,
      'ಅರ್ಧ': 0.5,
      'ೊಂದೂ': 1.5,
    },
    unitWords: [
      'ಕಿಲೋ',
      'ಗ್ರಾಂ',
      'ಲೀಟರ್',
      'ಮಿಲಿ',
      'ಮಿಲೀಲೀಟರ್',
      'ಪ್ಯಾಕೆಟ್',
      'ಪೀಸ್',
      'ಭಾಗ',
      'ಪೆಟ್ಟೆ',
      'ಸೀಸೆ',
      'ಕಿಟ್ಟು',
      'ತೀರೆ',
      'ಚೀಲ',
      'ಟ್ಯೂಬ್',
      'ಡಜನ್',
      'kg',
    ],
    priceWords: ['ರೂಪಾಯಿ', 'ರೂ', 'ಬೆಲೆ', 'ಮೌಲ್ಯ', 'ವೆಚ್ಚ'],
    separator: ',|ಮತ್ತು|ಹಾಗೂ',
  ),
  _LangConfig(
    code: 'ml-IN',
    label: 'മലയാളം',
    flag: '🌴',
    numberWords: {
      'പൂജ്യം': 0,
      'ഒന്ന്': 1,
      'രണ്ട്': 2,
      'മൂന്ന്': 3,
      'നാല്': 4,
      'അഞ്ച്': 5,
      'ആറ്': 6,
      'ഏഴ്': 7,
      'എട്ട്': 8,
      'ഒൻപത്': 9,
      'പത്ത്': 10,
      'പതിനൊന്ന്': 11,
      'പന്ത്രണ്ട്': 12,
      'പതിമൂന്ന്': 13,
      'പതിനാല്': 14,
      'പതിനഞ്ച്': 15,
      'പതിനാറ്': 16,
      'പതിനൊരുപത്സമ്': 17,
      'പതിനെട്ട്': 18,
      'പത്തൊമ്പത്': 19,
      'ഇരുപത്': 20,
      'മുപ്പത്': 30,
      'നാൽപത്': 40,
      'അൻപത്': 50,
      'അരകിലോ': 0.5,
      'ഒന്നര': 1.5,
    },
    unitWords: [
      'കിലോ',
      'ഗ്രാം',
      'ലിറ്റർ',
      'മിലി',
      'ഫാകറ്റ്',
      'പീസ്',
      'പാകെജ്ജ്',
      'പാച്ച്',
      'പെട്ടി',
      'കുപ്പി',
      'ജാർ',
      'കഥ',
      'ബാഗ്',
      'സാഷേ',
      'ടാൻബ്',
      'ഡസൻ',
      'kg',
    ],
    priceWords: ['രൂപ', 'രൂ', 'വിലയാണ്', 'വില', 'കിംവദം'],
    separator: ',|കൂടാതെ|എന്നും',
  ),
  _LangConfig(
    code: 'mr-IN',
    label: 'मराठी',
    flag: '🏔️',
    numberWords: {
      'शून्य': 0,
      'एक': 1,
      'दोन': 2,
      'तीन': 3,
      'चार': 4,
      'पाच': 5,
      'सहा': 6,
      'सात': 7,
      'आठ': 8,
      'नऊ': 9,
      'दहा': 10,
      'अकरा': 11,
      'बारा': 12,
      'तेरा': 13,
      'चौदा': 14,
      'पंधरा': 15,
      'सोळा': 16,
      'सतरा': 17,
      'अठरा': 18,
      'एकोणीस': 19,
      'वीस': 20,
      'तीस': 30,
      'चाळीस': 40,
      'पन्नास': 50,
      'साठ': 60,
      'सत्तर': 70,
      'अस्सी': 80,
      'नव्वद': 90,
      'शे': 100,
      'हजार': 1000,
      'अर्धा': 0.5,
      'डेढ': 1.5,
      'साडे': 2.5,
    },
    unitWords: [
      'किलो',
      'किलोग्राम',
      'ग्रॅम',
      'ग्राम',
      'लिटर',
      'लीटर',
      'मिली',
      'पीस',
      'पीसा',
      'पाकीट',
      'डब्बा',
      'बोतल',
      'जार',
      'बॉक्स',
      'बॅग',
      'सॅशे',
      'पाउच',
      'ट्यूब',
      'डजन',
      'kg',
    ],
    priceWords: ['रुपये', 'रु', 'रु.', 'किंमत', 'दर', 'खर्च'],
    separator: 'आणि|तसेच|व',
  ),
  _LangConfig(
    code: 'bn-IN',
    label: 'বাংলা',
    flag: '🎋',
    numberWords: {
      'শূন্য': 0,
      'এক': 1,
      'দুই': 2,
      'তিন': 3,
      'চার': 4,
      'পাঁচ': 5,
      'ছয়': 6,
      'সাত': 7,
      'আট': 8,
      'নয়': 9,
      'দশ': 10,
      'এগারো': 11,
      'বারো': 12,
      'তেরো': 13,
      'চৌদ্দ': 14,
      'পনের': 15,
      'ষোল': 16,
      'সতের': 17,
      'আঠারো': 18,
      'উনিশ': 19,
      'বিশ': 20,
      'ত্রিশ': 30,
      'চল্লিশ': 40,
      'পঞ্চাশ': 50,
      'ষাট': 60,
      'সত্তর': 70,
      'আশি': 80,
      'নব্বই': 90,
      'শত': 100,
      'হাজার': 1000,
      'অর্ধ': 0.5,
      'দেড়': 1.5,
    },
    unitWords: [
      'কেজি',
      'কিলোগ্রাম',
      'গ্রাম',
      'লিটার',
      'মি.লি',
      'পিস',
      'প্যাকেট',
      'প্যাক',
      'ডাব্বা',
      'বোতল',
      'জার',
      'বাক্স',
      'ব্যাগ',
      'থলি',
      'টিউব',
      'ডজন',
      'kg',
    ],
    priceWords: ['টাকা', 'রুপি', 'দাম', 'মুল্য', 'খরচ'],
    separator: ',|এবং|অথবা',
  ),
  _LangConfig(
    code: 'gu-IN',
    label: 'ગુજરાતી',
    flag: '🦚',
    numberWords: {
      'શૂન્ય': 0,
      'એક': 1,
      'બે': 2,
      'ત્રણ': 3,
      'ચાર': 4,
      'પાંચ': 5,
      'છ': 6,
      'સાત': 7,
      'આઠ': 8,
      'નવ': 9,
      'દસ': 10,
      'અગિયાર': 11,
      'બાર': 12,
      'તેર': 13,
      'ચૌદ': 14,
      'પંદર': 15,
      'સોળ': 16,
      'સત્તર': 17,
      'અઠાર': 18,
      'ઉનીસ': 19,
      'વીસ': 20,
      'ત્રીસ': 30,
      'ચાલીસ': 40,
      'પચાસ': 50,
      'સાઠ': 60,
      'સોતર': 70,
      'અસ્સી': 80,
      'નવ્વે': 90,
      'સો': 100,
      'હજાર': 1000,
      'અર્ધ': 0.5,
      'દોઢ': 1.5,
    },
    unitWords: [
      'કિલો',
      'કિલોગ્રામ',
      'ગ્રામ',
      'લિટર',
      'મિલી',
      'પીસ',
      'પીસું',
      'પેકેટ',
      'ડબ્બો',
      'બોટલ',
      'ભાંડું',
      'પેટી',
      'બેગ',
      'થેલું',
      'ટ્યુબ',
      'ડજન',
      'kg',
    ],
    priceWords: ['રૂપિયા', 'રૂ', 'રૂ.', 'ભાવ', 'દર', 'ખર્ચ'],
    separator: ',|અને|તથા',
  ),
  _LangConfig(
    code: 'pa-IN',
    label: 'ਪੰਜਾਬੀ',
    flag: '🌾',
    numberWords: {
      'ਸਿਫਰ': 0,
      'ਇੱਕ': 1,
      'ਦੋ': 2,
      'ਤਿੰਨ': 3,
      'ਚਾਰ': 4,
      'ਪੰਜ': 5,
      'ਛੇ': 6,
      'ਸੱਤ': 7,
      'ਅੱਠ': 8,
      'ਨੌਂ': 9,
      'ਦਸ': 10,
      'ਗਿਆਰਾਂ': 11,
      'ਬਾਰਾਂ': 12,
      'ਤੇਰਾਂ': 13,
      'ਚੌਦਾਂ': 14,
      'ਪੰਦਰਾਂ': 15,
      'ਸੋਲਾਂ': 16,
      'ਸਤਾਰਾਂ': 17,
      'ਅਠਾਰਾਂ': 18,
      'ਉਨੀਨੀ': 19,
      'ਬੀਹ': 20,
      'ਤੀਹ': 30,
      'ਚਾਲੀ': 40,
      'ਅੱਸੀ': 50,
      'ਸਾਠ': 60,
      'ਸਤਾਹ': 70,
      'ਅਸੀ': 80,
      'ਨਬੇ': 90,
      'ਸੌ': 100,
      'ਹਜ਼ਾਰ': 1000,
      'ਅੱਧ': 0.5,
      'ਡੇਢ': 1.5,
    },
    unitWords: [
      'ਕਿਲੋ',
      'ਕਿਲੋਗ੍ਰਾਮ',
      'ਗ੍ਰਾਮ',
      'ਲਿਟਰ',
      'ਮਿਲੀ',
      'ਪੀਸ',
      'ਪੀਸਾ',
      'ਪੈਕੇਟ',
      'ਡਿੱਬਾ',
      'ਬੋਤਲ',
      'ਜਾਰ',
      'ਡੱਬਾ',
      'ਬੈਗ',
      'ਥੈਲਾ',
      'ਟਿਊਬ',
      'ਦਰਜਨ',
      'kg',
    ],
    priceWords: ['ਰੁਪਏ', 'ਰੁ', 'ਰੁ.', 'ਕੀਮਤ', 'ਦਰ', 'ਖਰਚ'],
    separator: ',|ਅਤੇ|ਤੇ',
  ),
];

// ─── NLP Parser ───────────────────────────────────────────────────────────────

class ParsedItem {
  final String
  name; // Canonical English name used for inventory matching, product ID validation, editing, saving, duplicate matching, and stock deduction
  final String?
  displayName; // Display name in the selected language - only for UI rendering, never used for business logic
  final String?
  displayLanguage; // Language code of the display name (e.g., 'te', 'hi')
  final bool
  nameNeedsConfirmation; // Whether the product translation needs review
  final String? nameWarning; // Explanation for uncertain translation
  final double qty;
  final String unit;
  final double price;
  final double confidence;
  final bool catalogMatched;
  final String priceSource;
  final String? barcode;
  final String? productId;
  final double? gst;
  final String? priceWarning;
  final bool quantityPriceAmbiguous;
  bool isConfirmed;

  ParsedItem({
    required this.name,
    this.displayName,
    this.displayLanguage,
    this.nameNeedsConfirmation = false,
    this.nameWarning,
    required this.qty,
    required this.unit,
    required this.price,
    required this.confidence,
    this.catalogMatched = false,
    this.priceSource = 'missing',
    this.barcode,
    this.productId,
    this.gst,
    this.priceWarning,
    this.quantityPriceAmbiguous = false,
    bool? isConfirmed,
  }) : isConfirmed =
           isConfirmed ??
           VoiceItemConfirmation.shouldAutoConfirm(
             confidence: confidence,
             catalogMatched: catalogMatched,
             quantityPriceAmbiguous: quantityPriceAmbiguous,
           );

  Map<String, dynamic> toMap() => {
    'name': name,
    'product_name': name,
    'display_name': displayName,
    'display_language': displayLanguage,
    'name_needs_confirmation': nameNeedsConfirmation,
    'name_warning': nameWarning,
    'qty': qty,
    'quantity': qty,
    'unit': unit,
    'price': price,
    'total': qty * price,
    'confidence': confidence,
    'catalog_matched': catalogMatched,
    'price_source': priceSource,
    'price_missing': price <= 0,
    'needs_confirmation': quantityPriceAmbiguous,
    'quantity_price_ambiguous': quantityPriceAmbiguous,
    if (barcode != null && barcode!.isNotEmpty) 'barcode': barcode,
    if (productId != null && productId!.isNotEmpty) 'product_id': productId,
    if (gst != null) 'gst': gst,
    if (priceWarning != null && priceWarning!.isNotEmpty)
      'price_warning': priceWarning,
  };
}

class MultiLangVoiceParser {
  /// Normalise unit aliases to canonical short forms
  static const _unitAliases = <String, String>{
    'kilo': 'kg',
    'kilogram': 'kg',
    'kilograms': 'kg',
    'किलो': 'kg',
    'किलोग्राम': 'kg',
    'கிலோ': 'kg',
    'కిలో': 'kg',
    'ಕಿಲೋ': 'kg',
    'കിലോ': 'kg',
    'kেজি': 'kg',
    'ਕਿਲੋ': 'kg',
    'gram': 'g',
    'grams': 'g',
    'gm': 'g',
    'ग्राम': 'g',
    'ग्रॅम': 'g',
    'liter': 'L',
    'litre': 'L',
    'ltr': 'L',
    'लीटर': 'L',
    'लिटर': 'L',
    ' லிட்டர்': 'L',
    'milliliter': 'mL',
    'millilitre': 'mL',
    'ml': 'mL',
    'packet': 'pkt',
    'pack': 'pkt',
    'packs': 'pkt',
    'पैकेट': 'pkt',
    'पाकीट': 'pkt',
    'piece': 'pc',
    'pieces': 'pc',
    'pcs': 'pc',
    'bottle': 'btl',
    'bottles': 'btl',
    'box': 'box',
    'dozen': 'doz',
  };

  static String _normalizeUnit(String u) {
    final lower = u.toLowerCase().trim();

    // Exact match (first priority)
    if (_unitAliases.containsKey(lower)) return _unitAliases[lower]!;
    if (_unitAliases.containsKey(u)) return _unitAliases[u]!;

    // Fuzzy match (handle phonetic/typo variations)
    double bestScore = 0.6; // Threshold for fuzzy match
    String bestMatch = u;

    for (String alias in _unitAliases.keys) {
      double score = _calculateBigramSimilarity(lower, alias);
      if (score > bestScore) {
        bestScore = score;
        bestMatch = _unitAliases[alias]!;
      }
    }

    // Return fuzzy match if found, otherwise return original
    return bestScore > 0.6 ? bestMatch : u;
  }

  /// Replace language-specific number words with digits globally across ALL supported languages
  static String _replaceNumberWords(String text) {
    String result = text;
    for (final lang in _languages) {
      lang.numberWords.forEach((word, value) {
        result = result.replaceAll(word, ' $value ');
      });
    }
    return result;
  }

  // Price/currency words that must NEVER become product names
  static final _priceKeywordsV1 = RegExp(
    r'^(rupees?|rupee|rs|inr|rupe|rupaiye|rupaiya|paisa|paise|bucks|price|cost|amount|total|rate|charge|rupay)$',
    caseSensitive: false,
  );

  // Stop-words that should never be standalone product names
  static final _stopWordsV1 = RegExp(
    r'^(in|an|a|the|at|on|is|it|to|of|or|and|as|by|so|up|do|ka|ki|ke|ko|me|se|ho|hai)$',
    caseSensitive: false,
  );

  static final _fillerWords = RegExp(
    r'\b(i|want|need|give|me|some|of|add|please|can|get|also|with|for|rs|rupees|rupee|bucks|actually|aur|marrum|mariyu|mattu|price|cost|total|amount|rupeesand|add to bill|bill mein add karo|bill me add karo|add kar|add karo|paisa|paise)\b',
    caseSensitive: false,
  );

  static String _removeFillerWords(String text) {
    return text
        .replaceAll(_fillerWords, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Parse a single segment like "2 kg sugar 60" or "दो किलो आटा साठ"
  static Future<ParsedItem?> _parseSegment(
    String segment,
    _LangConfig lang, {
    List<Map<String, dynamic>>? knownProducts,
  }) async {
    String text = _removeFillerWords(
      _replaceNumberWords(segment.trim().toLowerCase()),
    );

    // Patterns tried in order of specificity (higher index = lower confidence):
    // [qty] [unit?] [name] [price]
    // Indian scripts character class + English
    const indianChar =
        r'[a-z\u0900-\u097f\u0b80-\u0bff\u0c00-\u0c7f\u0c80-\u0cff\u0d00-\u0d7f\u0980-\u09ff\u0a80-\u0aff\u0a00-\u0a7f]';
    const prodName = '$indianChar+(?:\\s+$indianChar+)*';
    const unitWord =
        r'(?:kg|kilo|kilos|kilogram|kilograms|g|gm|gram|grams|l|lt|ltr|liter|liters|litre|litres|ml|packet|packets|pkt|pkts|piece|pieces|pcs|pc|dozen|doz|box|boxes|bottle|bottles|pau|pav|can|cans|tin|tins|bar|bars|किलो|ग्राम|लीटर|पैकेट|पीस|டஜன்|கிலோ|லிட்டர்|కిలో|లీటరు|లీటర్లు|ಬೀಸ|ಲೀಟರ್)';

    // Patterns tried in order of specificity (higher index = lower confidence):
    final patterns = [
      // 0: "2 kg sugar 60" (qty + explicit unit + name + price)
      RegExp(
        '(\\d+\\.?\\d*)\\s*($unitWord)\\s+($prodName)\\s+(\\d+\\.?\\d*)',
        caseSensitive: false,
      ),
      // 1: "2 sugar 60" (qty + name + price, no unit)
      RegExp(
        '(\\d+\\.?\\d*)\\s+($prodName)\\s+(\\d+\\.?\\d*)',
        caseSensitive: false,
      ),
      // 2: "sugar 2 60" (name first + qty + price)
      RegExp(
        '($prodName)\\s+(\\d+\\.?\\d*)\\s+(\\d+\\.?\\d*)',
        caseSensitive: false,
      ),
      // 3: "2 kg sugar" (qty + explicit unit + name, no price)
      RegExp(
        '(\\d+\\.?\\d*)\\s*($unitWord)\\s+($prodName)',
        caseSensitive: false,
      ),
      // 4: "2 sugar" (qty + name, no price)
      RegExp('(\\d+\\.?\\d*)\\s+($prodName)', caseSensitive: false),
      // 5: "sugar 60" or "sugar 2" (name + one number)
      RegExp(
        '($prodName)\\s+(\\d+\\.?\\d*)\\s*(?:rupees?|rs\\.?|inr|rupya|rupaye)?',
        caseSensitive: false,
      ),
      // 6: "sugar" (just name)
      RegExp('($prodName)', caseSensitive: false),
    ];

    for (int pi = 0; pi < patterns.length; pi++) {
      final match = patterns[pi].firstMatch(text);
      if (match == null) continue;

      String name, rawUnit;
      double qty, price;
      var quantityPriceAmbiguous = false;

      if (pi == 0) {
        qty = double.tryParse(match.group(1) ?? '1') ?? 1;
        rawUnit = match.group(2) ?? '';
        name = match.group(3) ?? '';
        price = double.tryParse(match.group(4) ?? '0') ?? 0;
      } else if (pi == 1) {
        qty = double.tryParse(match.group(1) ?? '1') ?? 1;
        name = match.group(2) ?? '';
        price = double.tryParse(match.group(3) ?? '0') ?? 0;
        rawUnit = '';
      } else if (pi == 2) {
        name = match.group(1) ?? '';
        qty = double.tryParse(match.group(2) ?? '1') ?? 1;
        price = double.tryParse(match.group(3) ?? '0') ?? 0;
        rawUnit = '';
      } else if (pi == 3) {
        qty = double.tryParse(match.group(1) ?? '1') ?? 1;
        rawUnit = match.group(2) ?? '';
        name = match.group(3) ?? '';
        price = 0.0;
      } else if (pi == 4) {
        qty = double.tryParse(match.group(1) ?? '1') ?? 1;
        name = match.group(2) ?? '';
        price = 0.0;
        rawUnit = '';
      } else if (pi == 5) {
        name = match.group(1) ?? '';
        double val = double.tryParse(match.group(2) ?? '1') ?? 1;
        // If > 25 or currency mentioned, likely price. Otherwise likely quantity
        final bool hasCurrency =
            match
                .group(0)
                ?.contains(RegExp(r'rupee|rs|inr|rup', caseSensitive: false)) ??
            false;
        if (val > 25 || hasCurrency) {
          price = val;
          qty = 1.0;
        } else {
          qty = val;
          price = 0.0;
        }
        rawUnit = '';
        quantityPriceAmbiguous = !hasCurrency && val > 10 && val <= 25;
      } else {
        name = match.group(1) ?? '';
        qty = 1.0;
        price = 0.0;
        rawUnit = '';
      }

      name = name.trim();

      // GUARD: Reject pure price/currency keywords as product names
      if (_priceKeywordsV1.hasMatch(name)) continue;

      // GUARD: Reject single stop-words (in, an, a, the) as product names
      if (_stopWordsV1.hasMatch(name)) continue;

      if (name.length < 2) continue;

      // Check if rawUnit is actually part of the name (not a unit word)
      // We check globally across all languages to support mixed/Hinglish speech seamlessly
      final isUnit =
          _languages.any(
            (l) => l.unitWords.any(
              (u) => u.toLowerCase() == rawUnit.toLowerCase(),
            ),
          ) ||
          _unitAliases.containsKey(rawUnit.toLowerCase());
      if (!isUnit && rawUnit.isNotEmpty) {
        // rawUnit is probably a second word of the product name
        name = '$rawUnit $name'.trim();
        rawUnit = '';
      }

      final unit = rawUnit.isEmpty ? 'pc' : _normalizeUnit(rawUnit);

      // ✨ AUTO-SUGGESTION: Always try to match against known products to get correct price
      Map<String, dynamic>? suggestion;
      if (knownProducts != null && knownProducts.isNotEmpty) {
        suggestion = await _suggestProductMatch(name, knownProducts, lang.code);
        if (suggestion != null) {
          // Use suggested product name and price
          name = _toTitleCase(
            suggestion['name']?.toString() ??
                suggestion['product_name']?.toString() ??
                name,
          );
          // Always use database price, even if a price was detected from speech
          price = double.tryParse(suggestion['price']?.toString() ?? '0') ?? 0;
        }
      }

      final confidence = _computeConfidence(name, qty, price, pi);

      // 🔧 FIX: Debug logging for quantity parsing
      if (kDebugMode) {
        debugPrint(
          '🔍 [VoiceBilling] Parsed: name="$name", qty=$qty, price=$price, confidence=$confidence',
        );
      }

      return ParsedItem(
        name: _toTitleCase(name),
        qty: qty,
        unit: unit,
        price: price,
        confidence: confidence,
        quantityPriceAmbiguous: quantityPriceAmbiguous,
      );
    }
    return null;
  }

  static double _computeConfidence(
    String name,
    double qty,
    double price,
    int patternIndex,
  ) {
    double score = 1.0;

    // CRITICAL: Price validation (most important signal)
    if (price == 0)
      score -= 0.15; // No price spoken — still add to cart for manual entry
    if (price < 0) score -= 1.0; // Negative price (IMPOSSIBLE)
    if (price < 5 && price > 0) score -= 0.25; // Suspiciously low price (< ₹5)
    if (price > 100000) score -= 0.35; // Unrealistic price (> ₹100k)

    // CRITICAL: Name/quantity validation
    if (name.length < 2) score -= 0.25; // Too short product name
    if (qty > 100) score -= 0.45; // Very high quantity - MAJOR RED FLAG
    if (qty > 500) score -= 0.65; // Absurdly high quantity (> 500 units)
    if (qty < 0.1) score -= 0.25; // Invalid quantity (< 0.1)
    if (qty <= 0) score -= 0.5; // Non-positive quantity (CRITICAL)

    // MEDIUM: Pattern analysis
    if (qty == 1.0 && name.length > 15)
      score -= 0.10; // Long name with qty=1 (likely parse error)
    if (name.contains(RegExp(r'\d')))
      score -= 0.15; // Numbers in product name (parse error)

    // MEDIUM: Unusual combinations
    if (name.split(' ').length > 4) score -= 0.10; // Too many words in name

    // BOOST: Reasonable values (only if price > 0)
    if (price > 5 && price <= 5000)
      score += 0.25; // Very reasonable price range
    if (qty >= 0.25 && qty <= 100) score += 0.15; // Very reasonable quantity
    if (name.length >= 3 && name.length <= 20)
      score += 0.10; // Good name length

    // BOOST: Natural language signals
    if (RegExp(
      r'^[a-z\u0900-\u097f\u0b80-\u0bff\u0c00-\u0c7f]+$',
    ).hasMatch(name))
      score += 0.05; // Letters only = good

    // DEDUCT: Pattern fallback confidence (later patterns = lower confidence)
    score -=
        (0.10 *
        patternIndex); // Increased penalty for lower-confidence patterns

    return score.clamp(0.0, 1.0);
  }

  static String _toTitleCase(String s) {
    if (s.isEmpty) return s;
    return s
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  /// Main entry: parse full transcript with intelligent multi-item detection
  static Future<List<ParsedItem>> parse(
    String transcript,
    _LangConfig lang, {
    List<Map<String, dynamic>>? knownProducts,
  }) async {
    if (transcript.trim().isEmpty) return [];

    // ✅ PATCH: Normalize STT output before parsing — fixes ~40% of parse failures
    transcript = PhoneticNormalizer.normalize(transcript, lang.code);

    // First attempt: Split on commas, "and", "और", "மற்றும்" etc.
    final splitPattern = RegExp(
      r'[,।]|(?<!\d)\.(?!\d)|\band\b|\bplus\b|\baur\b|और|\binkaa\b|\bmariyum\b|\bmattu\b|మరియు|ಮತ್ತು|ਅਤੇ|\bnext\b|\bitem\b',
      caseSensitive: false,
    );
    final segments = transcript
        .split(splitPattern)
        .where((s) => s.trim().isNotEmpty)
        .toList();

    final items = <ParsedItem>[];
    for (final seg in segments) {
      final item = await _parseSegment(seg, lang, knownProducts: knownProducts);
      if (item != null) items.add(item);
    }

    // If we got good items, return them
    if (items.isNotEmpty) return items;

    // Second attempt: Smart segmentation for continuous speech like "three tomato 200 onion 300 rice 500"
    return await _parseMultipleItemsContinuous(
      transcript,
      lang,
      knownProducts: knownProducts,
    );
  }

  /// Auto-suggest product name and price from known catalog
  static Future<Map<String, dynamic>?> _suggestProductMatch(
    String voiceInput,
    List<Map<String, dynamic>>? knownProducts,
    String langCode,
  ) async {
    if (knownProducts == null || knownProducts.isEmpty || voiceInput.isEmpty)
      return null;

    voiceInput = voiceInput.toLowerCase().trim();

    // Attempt real-time translation if not English
    String translatedInput = voiceInput;
    if (langCode != 'en-IN') {
      try {
        final codePart = langCode.split('-').first;
        translatedInput = await FreeTranslatorService.translate(
          voiceInput,
          from: codePart,
          to: 'en',
        );
        translatedInput = translatedInput.toLowerCase().trim();
      } catch (e) {
        print("Translation failed during suggest");
      }
    }

    double bestScore = 0.0;
    Map<String, dynamic>? bestMatch;

    for (final product in knownProducts) {
      final prodName = (product['name'] ?? product['product_name'] ?? '')
          .toString()
          .toLowerCase()
          .trim();
      if (prodName.isEmpty) continue;

      // Check exact substrings with original input
      if (prodName.contains(voiceInput) || voiceInput.contains(prodName)) {
        bestScore = 1.0;
        bestMatch = product;
        break;
      }

      // Check exact substrings with translated input
      if (prodName.contains(translatedInput) ||
          translatedInput.contains(prodName)) {
        bestScore = 1.0;
        bestMatch = product;
        break;
      }

      // Advanced Levenshtein Fuzzy matching (on translated input for English catalogs)
      final similarityTrans = _calculateLevenshteinSimilarity(
        translatedInput,
        prodName,
      );
      final similarityOrig = _calculateLevenshteinSimilarity(
        voiceInput,
        prodName,
      );
      final similarity = similarityTrans > similarityOrig
          ? similarityTrans
          : similarityOrig;

      if (similarity > bestScore) {
        bestScore = similarity;
        bestMatch = product;
      }
    }

    // Return the untouched catalogue record. Product names are inventory identity
    // data here; translating and replacing them breaks exact matching at save time.
    // Localize the detected-item label in the widget layer instead.
    return bestScore > 0.5 ? bestMatch : null;
  }

  static double _calculateLevenshteinSimilarity(String s1, String s2) {
    s1 = s1.toLowerCase().trim();
    s2 = s2.toLowerCase().trim();
    if (s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    // Levenshtein distance
    List<int> v0 = List<int>.filled(s2.length + 1, 0);
    List<int> v1 = List<int>.filled(s2.length + 1, 0);

    for (int i = 0; i <= s2.length; i++) v0[i] = i;

    for (int i = 0; i < s1.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < s2.length; j++) {
        int cost = (s1[i] == s2[j]) ? 0 : 1;
        v1[j + 1] = [
          v1[j] + 1,
          v0[j + 1] + 1,
          v0[j] + cost,
        ].reduce((a, b) => a < b ? a : b);
      }
      for (int j = 0; j <= s2.length; j++) v0[j] = v1[j];
    }

    int maxLen = s1.length > s2.length ? s1.length : s2.length;
    return 1.0 - (v0[s2.length] / maxLen);
  }

  /// Calculate similarity between two strings using bigram coefficient (Dice)
  static double _calculateBigramSimilarity(String s1, String s2) {
    String a = s1.toLowerCase().trim();
    String b = s2.toLowerCase().trim();

    if (a == b) return 1.0;
    if (a.length < 2 || b.length < 2) return 0.0;

    // Expanded regional variant matching (HIGHEST PRIORITY)
    Map<String, Set<String>> variants = {
      // Vegetables
      'टमाटर': {
        'तमातर',
        'टमेटर',
        'तमेटर',
        'टमटर',
        'टमाटो',
        'टमेटो',
        'tamatar',
        'टमेटा',
      },
      'प्याज': {'प्यांज', 'प्याजा', 'प्यांजा', 'प्याज़', 'pyaaz'},
      'आलू': {'आलु', 'aloo'},
      'गाजर': {'गाजेर', 'गाजर', 'गजर', 'gajar'},
      'बीन्स': {'बींस', 'बीन्स', 'बीन', 'beans'},
      'पालक': {'पालिक', 'पालक', 'पालेक', 'palak'},
      'मटर': {'मटर', 'मतर', 'matar', 'मटर्स'},

      // Grains/Pantry items
      'चावल': {'चावल', 'चाबल', 'चाउल', 'chawal', 'rice', 'चावली'},
      'दाल': {'दालि', 'दाली', 'दालो', 'दाल', 'daal', 'धाली'},
      'नमक': {'नमकी', 'नमक', 'सॉल्ट', 'namak', 'salt'},
      'चीनी': {'चीनो', 'चीनी', 'सुगर', 'chini', 'sugar', 'चीने'},
      'मैदा': {'मेदा', 'मैदा', 'फ्लोर', 'maida'},
      'आटा': {
        'आटा',
        'आता',
        'अता',
        'अत्ता',
        'आटे',
        'atta',
        'flour',
      }, // ADDED अता variant
      // Dairy/Others
      'दही': {'दहीं', 'दही', 'योगर्ट', 'curd', 'दाही'},
      'दूध': {'दुध', 'दूध', 'milk', 'दूद', 'दुद्ध'},
      'घी': {'घी', 'घि', 'ghee', 'गी'},
      'मक्खन': {'मक्खन', 'मखन', 'butter'},
    };

    for (String key in variants.keys) {
      if (a == key && variants[key]!.contains(b))
        return 0.95; // EXACT key match in variants
      if (b == key && variants[key]!.contains(a)) return 0.95;
      // Cross-check: if a is in some variant set and b is the key
      for (String variantKey in variants.keys) {
        if (variants[variantKey]!.contains(a) && b == variantKey) return 0.90;
        if (variants[variantKey]!.contains(b) && a == variantKey) return 0.90;
      }
    }

    // Levenshtein distance (phonetic similarity)
    int distance = _levenshteinDistance(a, b);
    int maxLen = a.length > b.length ? a.length : b.length;
    double levenSim = 1.0 - (distance / maxLen);

    // Boost for small length differences (same word, different transliteration)
    if ((a.length - b.length).abs() <= 1)
      levenSim += 0.25; // INCREASED from 0.15/0.18
    if ((a.length - b.length).abs() == 0)
      levenSim += 0.20; // INCREASED from 0.10/0.12

    // Bigram matching (Jaccard similarity)
    Set<String> getBigrams(String str) {
      final bigrams = <String>{};
      for (int i = 0; i < str.length - 1; i++) {
        bigrams.add(str.substring(i, i + 2));
      }
      return bigrams;
    }

    final b1 = getBigrams(a);
    final b2 = getBigrams(b);
    if (b1.isEmpty || b2.isEmpty) {
      return levenSim.clamp(0.0, 1.0);
    }

    final intersection = b1.intersection(b2).length;
    double bigramJaccard = (2.0 * intersection) / (b1.length + b2.length);

    // Weight Levenshtein higher for transliteration variations
    double finalScore =
        (levenSim * 0.70) +
        (bigramJaccard * 0.30); // INCREASED Levenshtein weight from 0.65

    return finalScore.clamp(0.0, 1.0);
  }

  static int _levenshteinDistance(String a, String b) {
    List<List<int>> dp = List.generate(
      a.length + 1,
      (_) => List.filled(b.length + 1, 0),
    );

    for (int i = 0; i <= a.length; i++) dp[i][0] = i;
    for (int j = 0; j <= b.length; j++) dp[0][j] = j;

    for (int i = 1; i <= a.length; i++) {
      for (int j = 1; j <= b.length; j++) {
        int cost = a[i - 1] == b[j - 1] ? 0 : 1;
        int mind = [
          dp[i - 1][j] + 1,
          dp[i][j - 1] + 1,
          dp[i - 1][j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        dp[i][j] = mind;
      }
    }

    return dp[a.length][b.length];
  }

  /// Intelligently parse continuous speech with multiple items
  /// Looks for patterns: [quantity] [product_name] [price] [quantity] [product_name] [price] ...
  static Future<List<ParsedItem>> _parseMultipleItemsContinuous(
    String transcript,
    _LangConfig lang, {
    List<Map<String, dynamic>>? knownProducts,
  }) async {
    if (transcript.trim().isEmpty) return [];

    String normalized = _replaceNumberWords(transcript.trim().toLowerCase());
    final items = <ParsedItem>[];

    // Find all numbers (potential prices and quantities)
    final numbersPattern = RegExp(r'\d+\.?\d*');
    final numberMatches = numbersPattern.allMatches(normalized).toList();

    if (numberMatches.isEmpty) return [];

    // Strategy: Look for PRICE patterns (numbers >= 10 or last numbers that look like prices)
    // Work backwards from each price to find product+unit+qty
    Set<String> usedSegments = {};

    for (int i = numberMatches.length - 1; i >= 0; i--) {
      final numberMatch = numberMatches[i];
      final number = double.tryParse(numberMatch.group(0) ?? '0') ?? 0;

      // Skip very small numbers (likely quantities, not prices)
      if (number < 5 && i < numberMatches.length - 1) continue;

      // Get segment from previous price (or start) to this number
      int segmentStart = 0;
      for (int j = i - 1; j >= 0; j--) {
        final prevNum = double.tryParse(numberMatches[j].group(0) ?? '0') ?? 0;
        if (prevNum >= 5) {
          // Previous number is a price
          segmentStart = numberMatches[j].end;
          break;
        }
      }

      String segment = normalized
          .substring(segmentStart, numberMatch.start)
          .trim();
      if (segment.isEmpty || segment.length < 2) continue;

      // Avoid duplicate segments
      if (usedSegments.contains(segment)) continue;
      usedSegments.add(segment);

      // Try to parse this segment as "[qty] [unit] [name]" with price=$number
      String itemText = '$segment $number';
      final item = await _parseSegment(
        itemText,
        lang,
        knownProducts: knownProducts,
      );

      if (item != null && item.name.isNotEmpty && item.price > 0) {
        // Same product at the same price is one line item. Merge quantity.
        final existingIdx = items.indexWhere(
          (e) =>
              e.name.trim().toLowerCase() == item.name.trim().toLowerCase() &&
              (e.price - item.price).abs() < 0.01,
        );

        if (existingIdx >= 0) {
          final existing = items[existingIdx];
          items[existingIdx] = ParsedItem(
            name: existing.name,
            qty: existing.qty + item.qty,
            unit: item.unit.isNotEmpty ? item.unit : existing.unit,
            price: item.price,
            confidence: item.confidence,
            isConfirmed: existing.isConfirmed || item.isConfirmed,
          );
        } else {
          items.add(item);
        }
      }
    }

    // If intelligent parsing found items, return in order
    if (items.isNotEmpty) {
      // Keep insertion order so the bill matches the shopkeeper's spoken sequence
      return items;
    }

    // Strategy 2: Quantity-first continuous speech (e.g. "2 milk 1 bread 3 eggs" without explicit prices)
    if (numberMatches.length >= 2) {
      final qtyItems = <ParsedItem>[];
      for (int k = 0; k < numberMatches.length; k++) {
        final start = numberMatches[k].start;
        final end = (k < numberMatches.length - 1)
            ? numberMatches[k + 1].start
            : normalized.length;
        final seg = normalized.substring(start, end).trim();
        if (seg.isNotEmpty) {
          final it = await _parseSegment(
            seg,
            lang,
            knownProducts: knownProducts,
          );
          if (it != null && it.name.isNotEmpty) {
            qtyItems.add(it);
          }
        }
      }
      if (qtyItems.length >= 2) {
        return qtyItems;
      }
    }

    // Fallback: parse entire transcript as single item
    final fallbackItem = await _parseSegment(
      transcript,
      lang,
      knownProducts: knownProducts,
    );
    return fallbackItem != null ? [fallbackItem] : [];
  }

  /// Public API for testing: Get all language configs
  static Map<String, _LangConfig> get langConfigs {
    final Map<String, _LangConfig> configs = {};
    for (final lang in _languages) {
      configs[lang.code] = lang;
    }
    return configs;
  }

  /// Public API for testing: Calculate bigram similarity between two strings
  static double calculateBigramSimilarity(String s1, String s2) {
    return _calculateBigramSimilarity(s1, s2);
  }

  /// Public API for testing: Normalize unit aliases
  static String normalizeUnit(String u) {
    return _normalizeUnit(u);
  }

  /// Public API for testing: Compute confidence score
  static double computeConfidence(
    String name,
    double qty,
    double price,
    int patternIndex,
  ) {
    return _computeConfidence(name, qty, price, patternIndex);
  }
}

// ─── Widget ───────────────────────────────────────────────────────────────────

class VoiceBillingAssistant extends StatefulWidget {
  final Function(List<Map<String, dynamic>>) onOrderParsed;
  final List<Map<String, dynamic>>? knownProducts;
  final bool autoStart;
  final String? initialText;
  final String? initialLocale;

  const VoiceBillingAssistant({
    super.key,
    required this.onOrderParsed,
    this.knownProducts,
    this.autoStart = false,
    this.initialText,
    this.initialLocale,
  });

  @override
  State<VoiceBillingAssistant> createState() => _VoiceBillingAssistantState();
}

class _VoiceBillingAssistantState extends State<VoiceBillingAssistant>
    with TickerProviderStateMixin {
  late stt.SpeechToText _speech;
  late audio.Record _audioRecorder;
  bool _usingCloudAudioFallback = false;
  bool _startingCloudAudioFallback = false;
  String? _cloudRecordingPath;
  Timer? _cloudRecordingLimitTimer;
  final AudioLevelGate _audioLevelGate = AudioLevelGate();
  Timer? _levelSampleTimer;
  Future<void>? _levelSampleInFlight;
  Stopwatch? _cloudRecordingClock;
  bool _isListening = false;
  bool _isProcessing = false;
  String _transcript = '';
  String _hint = '';

  _LangConfig _selectedLang = _languages[0]; // default English
  bool _voiceLanguageManuallySelected = false;
  List<ParsedItem> ParsedItems = [];
  List<ParsedItem> _committedItems = [];
  List<ParsedItem> _lastPreviewItems = [];
  String _lastFinalTranscript = '';
  String _lastCommittedText = '';
  bool _shouldRestartListening = false;

  late AnimationController _pulseCtrl;
  late AnimationController _waveCtrl;

  late TextEditingController _transcriptCtrl;

  // Editable controllers for inline editing
  final _editControllers = <int, Map<String, TextEditingController>>{};
  void _clearEditControllers() {
    for (final m in _editControllers.values) {
      m.values.forEach((c) => c.dispose());
    }
    _editControllers.clear();
  }

  void _removeDetectedItem(int index) {
    if (index < 0 || index >= ParsedItems.length) return;

    setState(() {
      final removedItem = ParsedItems.removeAt(index);
      _committedItems.removeWhere((item) => identical(item, removedItem));

      final removedControllers = _editControllers.remove(index);
      removedControllers?.values.forEach((controller) => controller.dispose());

      final shiftedControllers = <int, Map<String, TextEditingController>>{};
      for (final entry in _editControllers.entries) {
        shiftedControllers[entry.key > index ? entry.key - 1 : entry.key] =
            entry.value;
      }
      _editControllers
        ..clear()
        ..addAll(shiftedControllers);
    });
  }

  bool _hasInitializedStt = false;
  bool _finalResultHandled = false;
  bool _usedCloudSTTForCurrentBill = false;
  bool _usedDeviceSTTForCurrentBill = false;
  final List<double> _sttConfidenceSamples = <double>[];
  String? _pendingSttWarning;
  List<String> _parseWarnings = [];
  String _interpretedText = '';

  _LangConfig _languageForCode(String? code) {
    if (code == null || code.trim().isEmpty) return _languages.first;
    for (final lang in _languages) {
      if (lang.code == code) return lang;
    }
    final prefix = code.split('-').first.toLowerCase();
    for (final lang in _languages) {
      if (lang.code.startsWith('${prefix}-')) return lang;
    }
    return _languages.first;
  }

  /// Voice-billing copy follows the language selected in this screen rather
  /// than only the app-wide locale. Curated Telugu labels also render offline.
  Locale get _selectedDisplayLocale =>
      Locale(_selectedLang.code.split('-').first.toLowerCase());

  static const Map<String, Map<String, String>> _voiceBillingLabels = {
    'hi': {
      'AI Voice Billing': 'AI वॉइस बिलिंग',
      'Speak naturally. Review before billing.':
          'स्वाभाविक रूप से बोलें। बिल बनाने से पहले विवरण जाँचें।',
      'Listening': 'सुन रहा है',
      'What I heard': 'मैंने क्या सुना',
      'Process': 'समझें',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'आपकी पहचानी गई आवाज़ यहाँ दिखेगी। बिल में जोड़ने से पहले वस्तुओं और चेतावनियों की जाँच करें।',
      'Please verify': 'कृपया जाँचें',
      'AI understood:': 'AI ने यह समझा:',
      'DETECTED ITEMS': 'पहचानी गई वस्तुएँ',
      'Custom item — not in inventory; no stock deduction.':
          'कस्टम वस्तु — इन्वेंटरी में नहीं है; स्टॉक नहीं घटेगा।',
      'Low confidence — please verify': 'पहचान का भरोसा कम है — कृपया जाँचें',
      'Price not found. Enter it in the bill before saving.':
          'कीमत नहीं मिली। सेव करने से पहले बिल में कीमत भरें।',
      'Original item name': 'वस्तु का मूल नाम',
      'Original catalogue name': 'कैटलॉग में मूल नाम',
      'Keep the catalogue name to deduct stock correctly.':
          'स्टॉक सही घटाने के लिए कैटलॉग वाला नाम रखें।',
      'Cancel': 'रद्द करें',
      'Save name': 'नाम सेव करें',
      'Qty': 'मात्रा',
      'Price': 'कीमत',
      'selected': 'चुने गए',
      'Clear': 'हटाएँ',
      'Add to Bill': 'बिल में जोड़ें',
      'No items were identified. Try again or enter the items manually.':
          'कोई वस्तु नहीं पहचानी गई। फिर बोलें या वस्तुएँ खुद दर्ज करें।',
    },
    'ta': {
      'AI Voice Billing': 'AI குரல் பில்லிங்',
      'Speak naturally. Review before billing.':
          'இயல்பாகப் பேசுங்கள். பில் செய்வதற்கு முன் விவரங்களைச் சரிபார்க்கவும்.',
      'Listening': 'கேட்கிறது',
      'What I heard': 'நான் கேட்டது',
      'Process': 'செயலாக்கு',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'நீங்கள் பேசியது இங்கே காட்டப்படும். பில்லில் சேர்ப்பதற்கு முன் கண்டறிந்த பொருட்களையும் எச்சரிக்கைகளையும் சரிபார்க்கவும்.',
      'Please verify': 'சரிபார்க்கவும்',
      'AI understood:': 'AI புரிந்துகொண்டது:',
      'DETECTED ITEMS': 'கண்டறிந்த பொருட்கள்',
      'Custom item — not in inventory; no stock deduction.':
          'தனிப்பயன் பொருள் — இருப்பில் இல்லை; ஸ்டாக் குறைக்கப்படாது.',
      'Low confidence — please verify':
          'அடையாளம் காண்பதில் நம்பிக்கை குறைவு — சரிபார்க்கவும்',
      'Price not found. Enter it in the bill before saving.':
          'விலை கிடைக்கவில்லை. சேமிப்பதற்கு முன் விலையை உள்ளிடவும்.',
      'Original item name': 'அசல் பொருளின் பெயர்',
      'Original catalogue name': 'பட்டியலில் உள்ள அசல் பெயர்',
      'Keep the catalogue name to deduct stock correctly.':
          'ஸ்டாக் சரியாகக் குறைய பட்டியலில் உள்ள பெயரை மாற்ற வேண்டாம்.',
      'Cancel': 'ரத்துசெய்',
      'Save name': 'பெயரைச் சேமி',
      'Qty': 'அளவு',
      'Price': 'விலை',
      'selected': 'தேர்ந்தெடுத்தவை',
      'Clear': 'அழி',
      'Add to Bill': 'பில்லில் சேர்',
      'No items were identified. Try again or enter the items manually.':
          'பொருட்கள் கண்டறியப்படவில்லை. மீண்டும் பேசுங்கள் அல்லது கையால் உள்ளிடுங்கள்.',
    },
    'te': {
      'AI Voice Billing': 'AI వాయిస్ బిల్లింగ్',
      'Speak naturally. Review before billing.':
          'సహజంగా మాట్లాడండి. బిల్లు చేసే ముందు వివరాలు పరిశీలించండి.',
      'Listening': 'వింటున్నాను',
      'What I heard': 'మీరు చెప్పింది',
      'Process': 'వివరాలను గుర్తించండి',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'మీరు మాట్లాడిన మాటలు ఇక్కడే ఉంటాయి. బిల్లులో చేర్చే ముందు గుర్తించిన వస్తువులు, హెచ్చరికలు పరిశీలించండి.',
      'Please verify': 'దయచేసి తనిఖీ చేయండి',
      'AI understood:': 'AI అర్థం చేసుకున్నది:',
      'DETECTED ITEMS': 'గుర్తించిన వస్తువులు',
      'Custom item — not in inventory; no stock deduction.':
          'దుకాణ నిల్వలో లేని కస్టమ్ వస్తువు; స్టాక్ తగ్గదు.',
      'Low confidence — please verify':
          'గుర్తింపు స్పష్టంగా లేదు — దయచేసి తనిఖీ చేయండి',
      'Price not found. Enter it in the bill before saving.':
          'ధర గుర్తించలేదు. సేవ్ చేసే ముందు బిల్లులో ధర నమోదు చేయండి.',
      'Original item name': 'వస్తువు అసలు పేరు',
      'Original catalogue name': 'కేటలాగ్‌లోని అసలు పేరు',
      'Keep the catalogue name to deduct stock correctly.':
          'స్టాక్ సరిగ్గా తగ్గాలంటే కేటలాగ్‌లోని పేరును అలాగే ఉంచండి.',
      'Cancel': 'రద్దు చేయండి',
      'Save name': 'పేరును సేవ్ చేయండి',
      'Qty': 'పరిమాణం',
      'Price': 'ధర',
      'selected': 'ఎంచుకున్నారు',
      'Clear': 'తొలగించండి',
      'Add to Bill': 'బిల్లులో చేర్చండి',
      'No items were identified. Try again or enter the items manually.':
          'వస్తువులు గుర్తించబడలేదు. మళ్లీ మాట్లాడండి లేదా వస్తువులను చేతితో నమోదు చేయండి.',
    },
    'kn': {
      'AI Voice Billing': 'AI ಧ್ವನಿ ಬಿಲ್ಲಿಂಗ್',
      'Speak naturally. Review before billing.':
          'ಸಹಜವಾಗಿ ಮಾತನಾಡಿ. ಬಿಲ್ ಮಾಡುವ ಮೊದಲು ವಿವರಗಳನ್ನು ಪರಿಶೀಲಿಸಿ.',
      'Listening': 'ಕೇಳಲಾಗುತ್ತಿದೆ',
      'What I heard': 'ನಾನು ಕೇಳಿದ್ದು',
      'Process': 'ಪ್ರಕ್ರಿಯೆಗೊಳಿಸಿ',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'ನೀವು ಮಾತನಾಡಿದ ಪದಗಳು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತವೆ. ಬಿಲ್‌ಗೆ ಸೇರಿಸುವ ಮೊದಲು ಗುರುತಿಸಿದ ವಸ್ತುಗಳು ಮತ್ತು ಎಚ್ಚರಿಕೆಗಳನ್ನು ಪರಿಶೀಲಿಸಿ.',
      'Please verify': 'ದಯವಿಟ್ಟು ಪರಿಶೀಲಿಸಿ',
      'AI understood:': 'AI ಅರ್ಥಮಾಡಿಕೊಂಡಿದ್ದು:',
      'DETECTED ITEMS': 'ಗುರುತಿಸಿದ ವಸ್ತುಗಳು',
      'Custom item — not in inventory; no stock deduction.':
          'ಕಸ್ಟಮ್ ವಸ್ತು — ದಾಸ್ತಾನಿನಲ್ಲಿ ಇಲ್ಲ; ಸ್ಟಾಕ್ ಕಡಿತವಾಗುವುದಿಲ್ಲ.',
      'Low confidence — please verify': 'ಗುರುತಿಸುವ ವಿಶ್ವಾಸ ಕಡಿಮೆ — ಪರಿಶೀಲಿಸಿ',
      'Price not found. Enter it in the bill before saving.':
          'ಬೆಲೆ ಸಿಗಲಿಲ್ಲ. ಉಳಿಸುವ ಮೊದಲು ಬಿಲ್‌ನಲ್ಲಿ ಬೆಲೆ ನಮೂದಿಸಿ.',
      'Original item name': 'ವಸ್ತುವಿನ ಮೂಲ ಹೆಸರು',
      'Original catalogue name': 'ಕ್ಯಾಟಲಾಗ್‌ನ ಮೂಲ ಹೆಸರು',
      'Keep the catalogue name to deduct stock correctly.':
          'ಸ್ಟಾಕ್ ಸರಿಯಾಗಿ ಕಡಿತಗೊಳ್ಳಲು ಕ್ಯಾಟಲಾಗ್ ಹೆಸರನ್ನೇ ಬಳಸಿ.',
      'Cancel': 'ರದ್ದುಮಾಡಿ',
      'Save name': 'ಹೆಸರನ್ನು ಉಳಿಸಿ',
      'Qty': 'ಪ್ರಮಾಣ',
      'Price': 'ಬೆಲೆ',
      'selected': 'ಆಯ್ಕೆಮಾಡಲಾಗಿದೆ',
      'Clear': 'ತೆರವುಗೊಳಿಸಿ',
      'Add to Bill': 'ಬಿಲ್‌ಗೆ ಸೇರಿಸಿ',
      'No items were identified. Try again or enter the items manually.':
          'ಯಾವುದೇ ವಸ್ತು ಗುರುತಿಸಲಿಲ್ಲ. ಮತ್ತೆ ಮಾತನಾಡಿ ಅಥವಾ ಕೈಯಾರೆ ನಮೂದಿಸಿ.',
    },
    'ml': {
      'AI Voice Billing': 'AI വോയ്സ് ബില്ലിംഗ്',
      'Speak naturally. Review before billing.':
          'സ്വാഭാവികമായി സംസാരിക്കുക. ബിൽ ചെയ്യുന്നതിന് മുമ്പ് വിവരങ്ങൾ പരിശോധിക്കുക.',
      'Listening': 'കേൾക്കുന്നു',
      'What I heard': 'ഞാൻ കേട്ടത്',
      'Process': 'പ്രോസസ് ചെയ്യുക',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'നിങ്ങൾ പറഞ്ഞത് ഇവിടെ കാണിക്കും. ബില്ലിൽ ചേർക്കുന്നതിന് മുമ്പ് കണ്ടെത്തിയ ഇനങ്ങളും മുന്നറിയിപ്പുകളും പരിശോധിക്കുക.',
      'Please verify': 'ദയവായി പരിശോധിക്കുക',
      'AI understood:': 'AI മനസ്സിലാക്കിയത്:',
      'DETECTED ITEMS': 'കണ്ടെത്തിയ ഇനങ്ങൾ',
      'Custom item — not in inventory; no stock deduction.':
          'കസ്റ്റം ഇനം — സ്റ്റോക്കിൽ ഇല്ല; സ്റ്റോക്ക് കുറയ്ക്കില്ല.',
      'Low confidence — please verify': 'തിരിച്ചറിയൽ ഉറപ്പില്ല — പരിശോധിക്കുക',
      'Price not found. Enter it in the bill before saving.':
          'വില കണ്ടെത്തിയില്ല. സേവ് ചെയ്യുന്നതിന് മുമ്പ് ബില്ലിൽ വില നൽകുക.',
      'Original item name': 'ഇനത്തിന്റെ യഥാർത്ഥ പേര്',
      'Original catalogue name': 'കാറ്റലോഗിലെ യഥാർത്ഥ പേര്',
      'Keep the catalogue name to deduct stock correctly.':
          'സ്റ്റോക്ക് ശരിയായി കുറയ്ക്കാൻ കാറ്റലോഗിലെ പേര് നിലനിർത്തുക.',
      'Cancel': 'റദ്ദാക്കുക',
      'Save name': 'പേര് സേവ് ചെയ്യുക',
      'Qty': 'അളവ്',
      'Price': 'വില',
      'selected': 'തിരഞ്ഞെടുത്തത്',
      'Clear': 'മായ്ക്കുക',
      'Add to Bill': 'ബില്ലിൽ ചേർക്കുക',
      'No items were identified. Try again or enter the items manually.':
          'ഇനങ്ങൾ കണ്ടെത്തിയില്ല. വീണ്ടും സംസാരിക്കുക അല്ലെങ്കിൽ കൈകൊണ്ട് നൽകുക.',
    },
    'mr': {
      'AI Voice Billing': 'AI व्हॉइस बिलिंग',
      'Speak naturally. Review before billing.':
          'नैसर्गिकपणे बोला. बिल करण्यापूर्वी तपशील तपासा.',
      'Listening': 'ऐकत आहे',
      'What I heard': 'मी ऐकलेले',
      'Process': 'प्रक्रिया करा',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'तुम्ही बोललेले शब्द येथे दिसतील. बिलात जोडण्यापूर्वी ओळखलेल्या वस्तू आणि सूचना तपासा.',
      'Please verify': 'कृपया तपासा',
      'AI understood:': 'AI ला समजले:',
      'DETECTED ITEMS': 'ओळखलेल्या वस्तू',
      'Custom item — not in inventory; no stock deduction.':
          'कस्टम वस्तू — साठ्यात नाही; स्टॉक कमी होणार नाही.',
      'Low confidence — please verify': 'ओळखण्याचा विश्वास कमी आहे — तपासा',
      'Price not found. Enter it in the bill before saving.':
          'किंमत सापडली नाही. सेव्ह करण्यापूर्वी बिलात किंमत भरा.',
      'Original item name': 'वस्तूचे मूळ नाव',
      'Original catalogue name': 'कॅटलॉगमधील मूळ नाव',
      'Keep the catalogue name to deduct stock correctly.':
          'स्टॉक योग्यरीत्या कमी होण्यासाठी कॅटलॉगमधील नाव तसेच ठेवा.',
      'Cancel': 'रद्द करा',
      'Save name': 'नाव जतन करा',
      'Qty': 'प्रमाण',
      'Price': 'किंमत',
      'selected': 'निवडले',
      'Clear': 'पुसून टाका',
      'Add to Bill': 'बिलात जोडा',
      'No items were identified. Try again or enter the items manually.':
          'वस्तू ओळखल्या गेल्या नाहीत. पुन्हा बोला किंवा हाताने नोंदवा.',
    },
    'bn': {
      'AI Voice Billing': 'AI ভয়েস বিলিং',
      'Speak naturally. Review before billing.':
          'স্বাভাবিকভাবে বলুন। বিল করার আগে বিবরণ যাচাই করুন।',
      'Listening': 'শুনছে',
      'What I heard': 'আমি যা শুনেছি',
      'Process': 'প্রক্রিয়া করুন',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'আপনার বলা কথাগুলি এখানে দেখা যাবে। বিলে যোগ করার আগে শনাক্ত করা পণ্য ও সতর্কবার্তা যাচাই করুন।',
      'Please verify': 'অনুগ্রহ করে যাচাই করুন',
      'AI understood:': 'AI যা বুঝেছে:',
      'DETECTED ITEMS': 'শনাক্ত করা পণ্য',
      'Custom item — not in inventory; no stock deduction.':
          'কাস্টম পণ্য — ইনভেন্টরিতে নেই; স্টক কমবে না।',
      'Low confidence — please verify': 'শনাক্তকরণে আস্থা কম — যাচাই করুন',
      'Price not found. Enter it in the bill before saving.':
          'দাম পাওয়া যায়নি। সংরক্ষণের আগে বিলে দাম লিখুন।',
      'Original item name': 'পণ্যের আসল নাম',
      'Original catalogue name': 'ক্যাটালগের আসল নাম',
      'Keep the catalogue name to deduct stock correctly.':
          'স্টক সঠিকভাবে কমাতে ক্যাটালগের নামটি অপরিবর্তিত রাখুন।',
      'Cancel': 'বাতিল',
      'Save name': 'নাম সংরক্ষণ করুন',
      'Qty': 'পরিমাণ',
      'Price': 'দাম',
      'selected': 'নির্বাচিত',
      'Clear': 'মুছুন',
      'Add to Bill': 'বিলে যোগ করুন',
      'No items were identified. Try again or enter the items manually.':
          'কোনও পণ্য শনাক্ত হয়নি। আবার বলুন অথবা হাতে লিখুন।',
    },
    'gu': {
      'AI Voice Billing': 'AI વૉઇસ બિલિંગ',
      'Speak naturally. Review before billing.':
          'સ્વાભાવિક રીતે બોલો. બિલ બનાવતા પહેલાં વિગતો તપાસો.',
      'Listening': 'સાંભળી રહ્યું છે',
      'What I heard': 'મેં જે સાંભળ્યું',
      'Process': 'પ્રક્રિયા કરો',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'તમે બોલેલા શબ્દો અહીં દેખાશે. બિલમાં ઉમેરતા પહેલાં ઓળખાયેલી વસ્તુઓ અને ચેતવણીઓ તપાસો.',
      'Please verify': 'કૃપા કરીને તપાસો',
      'AI understood:': 'AI એ સમજ્યું:',
      'DETECTED ITEMS': 'ઓળખાયેલી વસ્તુઓ',
      'Custom item — not in inventory; no stock deduction.':
          'કસ્ટમ વસ્તુ — ઇન્વેન્ટરીમાં નથી; સ્ટોક ઘટશે નહીં.',
      'Low confidence — please verify': 'ઓળખ અંગે ખાતરી ઓછી છે — તપાસો',
      'Price not found. Enter it in the bill before saving.':
          'કિંમત મળી નથી. સેવ કરતા પહેલાં બિલમાં કિંમત દાખલ કરો.',
      'Original item name': 'વસ્તુનું મૂળ નામ',
      'Original catalogue name': 'કૅટલોગમાં મૂળ નામ',
      'Keep the catalogue name to deduct stock correctly.':
          'સ્ટોક યોગ્ય રીતે ઘટાડવા કૅટલોગનું નામ જાળવો.',
      'Cancel': 'રદ કરો',
      'Save name': 'નામ સાચવો',
      'Qty': 'જથ્થો',
      'Price': 'કિંમત',
      'selected': 'પસંદ કરેલ',
      'Clear': 'સાફ કરો',
      'Add to Bill': 'બિલમાં ઉમેરો',
      'No items were identified. Try again or enter the items manually.':
          'કોઈ વસ્તુ ઓળખાઈ નથી. ફરી બોલો અથવા વસ્તુઓ જાતે દાખલ કરો.',
    },
    'pa': {
      'AI Voice Billing': 'AI ਵੌਇਸ ਬਿਲਿੰਗ',
      'Speak naturally. Review before billing.':
          'ਕੁਦਰਤੀ ਤਰੀਕੇ ਨਾਲ ਬੋਲੋ। ਬਿੱਲ ਬਣਾਉਣ ਤੋਂ ਪਹਿਲਾਂ ਵੇਰਵੇ ਜਾਂਚੋ।',
      'Listening': 'ਸੁਣ ਰਿਹਾ ਹੈ',
      'What I heard': 'ਮੈਂ ਜੋ ਸੁਣਿਆ',
      'Process': 'ਪ੍ਰਕਿਰਿਆ ਕਰੋ',
      'Your recognized speech stays here. Review detected items and warnings before adding to the bill.':
          'ਤੁਹਾਡੇ ਬੋਲੇ ਸ਼ਬਦ ਇੱਥੇ ਦਿਖਣਗੇ। ਬਿੱਲ ਵਿੱਚ ਜੋੜਨ ਤੋਂ ਪਹਿਲਾਂ ਪਛਾਣੀਆਂ ਚੀਜ਼ਾਂ ਅਤੇ ਚੇਤਾਵਨੀਆਂ ਜਾਂਚੋ।',
      'Please verify': 'ਕਿਰਪਾ ਕਰਕੇ ਜਾਂਚੋ',
      'AI understood:': 'AI ਨੇ ਇਹ ਸਮਝਿਆ:',
      'DETECTED ITEMS': 'ਪਛਾਣੀਆਂ ਚੀਜ਼ਾਂ',
      'Custom item — not in inventory; no stock deduction.':
          'ਕਸਟਮ ਚੀਜ਼ — ਸਟਾਕ ਵਿੱਚ ਨਹੀਂ; ਸਟਾਕ ਨਹੀਂ ਘਟੇਗਾ।',
      'Low confidence — please verify': 'ਪਛਾਣ ਬਾਰੇ ਭਰੋਸਾ ਘੱਟ ਹੈ — ਜਾਂਚੋ',
      'Price not found. Enter it in the bill before saving.':
          'ਕੀਮਤ ਨਹੀਂ ਮਿਲੀ। ਸੇਵ ਕਰਨ ਤੋਂ ਪਹਿਲਾਂ ਬਿੱਲ ਵਿੱਚ ਕੀਮਤ ਭਰੋ।',
      'Original item name': 'ਚੀਜ਼ ਦਾ ਅਸਲ ਨਾਮ',
      'Original catalogue name': 'ਕੈਟਾਲਾਗ ਵਿੱਚ ਅਸਲ ਨਾਮ',
      'Keep the catalogue name to deduct stock correctly.':
          'ਸਟਾਕ ਸਹੀ ਘਟਾਉਣ ਲਈ ਕੈਟਾਲਾਗ ਵਾਲਾ ਨਾਮ ਰੱਖੋ।',
      'Cancel': 'ਰੱਦ ਕਰੋ',
      'Save name': 'ਨਾਮ ਸੰਭਾਲੋ',
      'Qty': 'ਮਾਤਰਾ',
      'Price': 'ਕੀਮਤ',
      'selected': 'ਚੁਣੀਆਂ',
      'Clear': 'ਸਾਫ਼ ਕਰੋ',
      'Add to Bill': 'ਬਿੱਲ ਵਿੱਚ ਜੋੜੋ',
      'No items were identified. Try again or enter the items manually.':
          'ਕੋਈ ਚੀਜ਼ ਪਛਾਣੀ ਨਹੀਂ ਗਈ। ਦੁਬਾਰਾ ਬੋਲੋ ਜਾਂ ਹੱਥ ਨਾਲ ਦਾਖ਼ਲ ਕਰੋ।',
    },
  };
  String _voiceBillingLabel(String source) =>
      _voiceBillingLabels[_selectedDisplayLocale.languageCode]?[source] ??
      VoiceBillingLocalization.label(
        source,
        _selectedDisplayLocale.languageCode,
      );

  String get _spokenPlaceholderText {
    if (_isProcessing) {
      return _voiceBillingLabel('Understanding your order');
    }
    if (_isListening) {
      return _voiceBillingLabel('Words appear here as you speak');
    }
    return _hint;
  }

  String get _liveSpokenPreview => _transcriptCtrl.text.trim();

  String _catalogKey(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  Map<String, dynamic>? _findKnownProductById(String productId) {
    final wantedId = productId.trim();
    if (wantedId.isEmpty) return null;
    for (final product
        in widget.knownProducts ?? const <Map<String, dynamic>>[]) {
      final id =
          (product['id'] ?? product['product_id'] ?? product['productId'] ?? '')
              .toString()
              .trim();
      if (id.isNotEmpty && id == wantedId) return product;
    }
    return null;
  }

  Map<String, dynamic>? _findKnownProduct(String productName, {String? sku}) {
    final wantedName = _catalogKey(productName);
    final wantedSku = (sku ?? '').trim().toLowerCase();
    for (final product
        in widget.knownProducts ?? const <Map<String, dynamic>>[]) {
      final name =
          (product['product_name'] ??
                  product['name'] ??
                  product['productName'] ??
                  product['itemName'] ??
                  '')
              .toString()
              .trim();
      final productSku =
          (product['sku'] ??
                  product['product_code'] ??
                  product['item_code'] ??
                  '')
              .toString()
              .trim()
              .toLowerCase();
      final sameName =
          name.isNotEmpty &&
          (name.toLowerCase() == productName.toLowerCase() ||
              (wantedName.isNotEmpty && _catalogKey(name) == wantedName));
      final sameSku =
          wantedSku.isNotEmpty &&
          productSku.isNotEmpty &&
          productSku == wantedSku;
      if (sameName || sameSku) return product;
    }
    return null;
  }

  String _catalogProductName(Map<String, dynamic> product) =>
      (product['product_name'] ??
              product['name'] ??
              product['productName'] ??
              product['itemName'] ??
              '')
          .toString()
          .trim();

  Future<void> _recordShopVoiceAlias({
    required String aliasText,
    required String correctedProductName,
  }) async {
    final cleanAlias = aliasText.trim();
    final cleanProductName = correctedProductName.trim();
    if (cleanAlias.isEmpty || cleanProductName.isEmpty) return;

    try {
      final response =
          await ApiClient.postJson(ApiClient.voiceBillingAliasesEndpoint, {
            'alias_text': cleanAlias,
            'product_name': cleanProductName,
            'language_code': _selectedLang.code,
          });
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (kDebugMode) {
          debugPrint(
            'Shop voice alias was not saved (HTTP ${response.statusCode}).',
          );
        }
      } else if (kDebugMode) {
        debugPrint('Shop-scoped voice alias confirmation synced.');
      }
    } catch (error) {
      // Learning is best-effort and must never block adding a reviewed bill.
      if (kDebugMode) {
        debugPrint('Shop voice-alias sync unavailable: ${error.runtimeType}');
      }
    }
  }

  Set<String> _voiceCatalogTokens(String value) => value
      .toLowerCase()
      .replaceAll(
        RegExp(
          r'[^a-z0-9\u0900-\u0d7f\u0980-\u09ff\u0a00-\u0aff\u0b80-\u0bff\u0c00-\u0c7f\u0c80-\u0cff\u0d00-\u0d7f\s]',
        ),
        ' ',
      )
      .split(RegExp(r'\s+'))
      .where((token) => token.length >= 2)
      .toSet();

  /// A model-provided product ID is not trusted by itself: the returned name
  /// must agree with that catalogue row or be a unique alias/subset match.
  /// This prevents a high-confidence AI response for "sugar" from attaching a
  /// different product ID (such as rice) and deducting the wrong stock.
  bool _isProductNameConsistentWithCatalog(
    String proposedName,
    Map<String, dynamic> product,
  ) {
    final catalogName = _catalogProductName(product);
    if (proposedName.trim().isEmpty || catalogName.isEmpty) return false;

    if (proposedName.trim().toLowerCase() == catalogName.toLowerCase()) {
      return true;
    }
    final proposedKey = _catalogKey(proposedName);
    final catalogKey = _catalogKey(catalogName);
    if (proposedKey.isNotEmpty && proposedKey == catalogKey) return true;

    final alias = PhoneticProductResolver.resolve(proposedName);
    final aliasKey = alias == null ? '' : _catalogKey(alias);
    if (aliasKey.isNotEmpty && aliasKey == catalogKey) return true;

    final proposedTokens = _voiceCatalogTokens(proposedName);
    final catalogTokens = _voiceCatalogTokens(catalogName);
    if (proposedTokens.isEmpty || !catalogTokens.containsAll(proposedTokens)) {
      return false;
    }

    // A short/generic name such as "oil" must not choose between multiple
    // catalog products like coconut oil and sunflower oil.
    final plausible = (widget.knownProducts ?? const <Map<String, dynamic>>[])
        .where((candidate) {
          if (candidate['source'] == 'Sales History') return false;
          return _voiceCatalogTokens(
            _catalogProductName(candidate),
          ).containsAll(proposedTokens);
        })
        .toList();
    return plausible.length == 1 && identical(plausible.single, product);
  }

  Future<
    ({List<ParsedItem> items, List<String> warnings, String interpretedText})
  >
  _parseWithGroq(String transcript) async {
    final response = await ApiClient.postJson(
      ApiClient.voiceBillingParseEndpoint,
      {'transcript': transcript, 'language_code': _selectedLang.code},
    );

    dynamic responseBody;
    try {
      responseBody = jsonDecode(response.body);
    } catch (_) {
      responseBody = null;
    }
    return _parseGroqResponseBody(response.statusCode, responseBody);
  }

  ({List<ParsedItem> items, List<String> warnings, String interpretedText})
  _parseGroqResponseBody(int statusCode, dynamic responseBody) {
    if (statusCode < 200 || statusCode >= 300) {
      final detail = responseBody is Map
          ? (responseBody['detail'] ?? responseBody['message'])?.toString().trim()
          : null;
      final message = detail?.isNotEmpty == true
          ? detail!
          : switch (statusCode) {
              408 || 504 =>
                'Speech recognition timed out. Please record a shorter phrase.',
              429 => 'Sarvam speech recognition is busy. Please retry.',
              502 || 503 =>
                'Sarvam could not transcribe the audio right now. Please retry in a moment.',
              401 || 403 =>
                'Voice billing speech recognition is not configured. Please contact the app administrator.',
              413 || 415 || 422 =>
                'The audio could not be accepted. Please record a shorter, clearer phrase.',
              _ => 'Voice billing failed (HTTP $statusCode). Please retry or enter the item manually.',
            };
      throw VoiceBillingApiException(
        statusCode: statusCode,
        message: message,
      );
    }
    if (responseBody is! Map) {
      throw const FormatException('Invalid Groq voice-billing response.');
    }

    final payload = Map<String, dynamic>.from(responseBody);
    final interpretedText = (payload['interpreted_text_en'] ?? '')
        .toString()
        .trim();
    final items = <ParsedItem>[];
    final warnings = <String>[];
    // Backend safety signals must never be silently dropped: an item the
    // server flagged as unconfirmed, quantity-unverified, unit-mismatched or
    // ambiguous stays unconfirmed and produces a review warning.
    bool payloadNeedsConfirmation = false;
    final payloadAmbiguous = payload['ambiguous_candidates'];
    if (payload['needs_confirmation'] == true) {
      payloadNeedsConfirmation = true;
    }
    if (payloadAmbiguous is List && payloadAmbiguous.isNotEmpty) {
      payloadNeedsConfirmation = true;
    }
    final rawItems = payload['items'];
    if (rawItems is List) {
      for (final rawValue in rawItems) {
        if (rawValue is! Map) continue;
        final raw = Map<String, dynamic>.from(rawValue);
        final safetyNotes = <String>[];
        if (raw['needs_confirmation'] == true) {
          safetyNotes.add('needs confirmation');
        }
        if (raw['quantity_grounded'] == false) {
          safetyNotes.add('quantity could not be verified');
        }
        if (raw['unit_mismatch'] == true) {
          safetyNotes.add('unit may not match the product');
        }
        final ambiguous = raw['ambiguous_candidates'];
        if (ambiguous is List && ambiguous.isNotEmpty) {
          safetyNotes.add('multiple catalogue candidates matched');
        } else if (ambiguous is String && ambiguous.trim().isNotEmpty) {
          safetyNotes.add('multiple catalogue candidates matched');
        }
        if (safetyNotes.isNotEmpty) {
          final label =
              (raw['product_name'] ?? raw['name'] ?? raw['item'] ?? 'item')
                  .toString()
                  .trim();
          final note =
              '"$label" needs review: ${safetyNotes.join(', ')}. Verify before billing.';
          if (!warnings.contains(note)) warnings.add(note);
        }
        final name = (raw['product_name'] ?? raw['name'] ?? raw['item'] ?? '')
            .toString()
            .trim();
        final rawProductId = (raw['product_id'] ?? '').toString().trim();
        // Extract backend-provided display name fields for native-language display
        final displayName =
            (raw['display_name'] ?? raw['product_name_local'] ?? '')
                .toString()
                .trim();
        final displayLanguage = (raw['display_language'] ?? '')
            .toString()
            .trim();
        final nameNeedsConfirmation = raw['name_needs_confirmation'] == true;
        final nameWarning = (raw['name_warning'] ?? '').toString().trim();

        // Cache server-provided local name for offline display
        if (name.isNotEmpty && displayName.isNotEmpty) {
          final cacheKey =
              '${rawProductId.isNotEmpty ? rawProductId : name.toLowerCase()}_$displayLanguage';
          _serverLocalNames[cacheKey] = displayName;
        }
        final quantity = double.tryParse(
          (raw['quantity'] ?? raw['qty'] ?? '').toString(),
        );
        final spokenPrice = double.tryParse(
          (raw['unit_price'] ?? raw['price'] ?? '').toString(),
        );
        final confidence =
            double.tryParse((raw['confidence'] ?? '0').toString()) ?? 0;
        const confidenceInferredWarning =
            'The product phrase was found in the original speech, but the AI confidence score was missing or low. Verify the item.';
        const quantityInferredWarning =
            'Quantity was recovered from the spoken number and unit. Verify it before billing.';
        if (raw['confidence_inferred'] == true &&
            !warnings.contains(confidenceInferredWarning)) {
          warnings.add(confidenceInferredWarning);
        }
        if (raw['quantity_inferred'] == true &&
            !warnings.contains(quantityInferredWarning)) {
          warnings.add(quantityInferredWarning);
        }
        final quantityPriceAmbiguous =
            VoiceBillingSafetyPolicy.requiresManualReview(raw);
        if (quantityPriceAmbiguous) {
          final serverReviewText =
              (raw['confirmation_question'] ??
                      raw['review_reason'] ??
                      raw['unit_warning'] ??
                      '')
                  .toString()
                  .trim();
          final reviewWarning = serverReviewText.isNotEmpty
              ? serverReviewText
              : 'Please verify the quantity, unit and price for "$name" before billing.';
          if (!warnings.contains(reviewWarning)) warnings.add(reviewWarning);
        }
        if (name.isEmpty ||
            quantity == null ||
            !quantity.isFinite ||
            quantity <= 0 ||
            !VoiceBillingSafetyPolicy.hasValidConfidence(confidence) ||
            confidence < 0.72) {
          if (name.isNotEmpty &&
              !warnings.contains(
                'Please repeat or manually select "$name"; I could not safely verify it.',
              )) {
            warnings.add(
              'Please repeat or manually select "$name"; I could not safely verify it.',
            );
          }
          continue;
        }

        // The backend returns a real product_id only when its independent
        // catalogue evidence check succeeds. Require that ID to exist in this
        // device's shop catalogue too; a similar name or high AI confidence is
        // not sufficient to authorize stock-backed billing.
        final serverAuthorizedCatalogLink =
            VoiceBillingPricePolicy.serverAllowsCatalogLink(
              catalogMatched: raw['catalog_matched'],
              productId: rawProductId,
            );
        final idMatchedProduct = serverAuthorizedCatalogLink
            ? _findKnownProductById(rawProductId)
            : null;
        final idNameMismatch =
            idMatchedProduct != null &&
            !_isProductNameConsistentWithCatalog(name, idMatchedProduct);
        final inactiveProduct = idMatchedProduct != null &&
            !ProductSaleValidator.isProductActive(idMatchedProduct);
        final unknownProductId =
            serverAuthorizedCatalogLink && idMatchedProduct == null;

        // Never silently replace a mismatched product_id with another product
        // by name, and never link inactive products to stock.
        final Map<String, dynamic>? knownProduct =
            (!serverAuthorizedCatalogLink ||
                    idMatchedProduct == null ||
                    idNameMismatch ||
                    inactiveProduct)
                ? null
                : idMatchedProduct;

        if (inactiveProduct) {
          final warning =
              'Product "$name" is inactive in your shop catalogue and cannot be billed from inventory.';
          if (!warnings.contains(warning)) warnings.add(warning);
        }

        if (knownProduct == null) {
          // An unlisted item can still be billed as a custom invoice line when
          // the cashier reviews it. It must not inherit a product ID, barcode,
          // catalogue price, or stock deduction. Preserve the detected/spoken
          // price; when none was recognized, let the cashier enter it below.
          final hasSpokenPrice =
              spokenPrice != null && spokenPrice.isFinite && spokenPrice > 0;
          final unit = (raw['unit'] ?? raw['unit_name'] ?? 'pc')
              .toString()
              .trim();
          final warning = inactiveProduct
              ? 'Product "$name" is inactive in your shop catalogue and cannot be billed from inventory.'
              : idNameMismatch
              ? 'The AI product name "$name" conflicts with its catalogue ID. It was not linked to inventory; confirm the exact item manually. No stock will be deducted.'
              : unknownProductId
              ? 'The AI returned an unknown catalogue ID for "$name". Select the correct item manually; no stock will be deducted.'
              : hasSpokenPrice
              ? '"$name" is not in this shop catalogue. It can be billed as a custom item with no stock deduction; verify its name and price.'
              : '"$name" is not in this shop catalogue and no price was detected. Review the name and enter a selling price; no stock will be deducted.';
          if (!warnings.contains(warning)) warnings.add(warning);
          items.add(
            ParsedItem(
              name: name,
              displayName: displayName.isNotEmpty ? displayName : null,
              displayLanguage: displayLanguage.isNotEmpty
                  ? displayLanguage
                  : null,
              nameNeedsConfirmation: nameNeedsConfirmation,
              nameWarning: nameWarning.isNotEmpty ? nameWarning : null,
              qty: quantity,
              unit: unit.isEmpty ? 'pc' : unit,
              price: hasSpokenPrice ? spokenPrice : 0.0,
              confidence: confidence,
              catalogMatched: false,
              priceSource: hasSpokenPrice ? 'spoken' : 'missing',
              gst: double.tryParse(
                (raw['gst_percent'] ?? raw['gst'] ?? raw['tax_percent'] ?? '')
                    .toString(),
              ),
              priceWarning: warning,
              quantityPriceAmbiguous: quantityPriceAmbiguous,
              isConfirmed: false,
            ),
          );
          continue;
        }

        final canonicalName =
            (knownProduct['product_name'] ??
                    knownProduct['name'] ??
                    knownProduct['productName'] ??
                    knownProduct['itemName'] ??
                    '')
                .toString()
                .trim();
        if (canonicalName.isEmpty) {
          final warning =
              'The matched product has no saved name. Fix the product in inventory before billing.';
          if (!warnings.contains(warning)) warnings.add(warning);
          continue;
        }

        final catalogPrice = double.tryParse(
          (knownProduct['unit_price'] ??
                  knownProduct['selling_price'] ??
                  knownProduct['sale_price'] ??
                  knownProduct['price'] ??
                  '')
              .toString(),
        );
        final priceResolution = VoiceBillingPricePolicy.resolveParsedPrice(
          rawPriceSource: raw['price_source']?.toString(),
          detectedPrice: spokenPrice,
          cataloguePrice: catalogPrice,
          productName: canonicalName,
          spokenPriceNeedsConfirmation: raw['price_needs_confirmation'] == true,
        );
        if (!priceResolution.hasPrice) {
          final warning =
              'No valid selling price is saved for $canonicalName. Update its price or speak a selling price before billing.';
          if (!warnings.contains(warning)) warnings.add(warning);
          continue;
        }

        String? priceWarning = (raw['price_warning'] ?? '').toString().trim();
        final resolutionWarning = priceResolution.warning;
        if (resolutionWarning != null && resolutionWarning.isNotEmpty) {
          priceWarning = priceWarning.isEmpty
              ? resolutionWarning
              : '$priceWarning $resolutionWarning';
          if (!warnings.contains(resolutionWarning)) {
            warnings.add(resolutionWarning);
          }
        }
        // The backend also reports these inferred fields separately.
        // Keep them as individual warnings so offline language dictionaries
        // can translate each message without losing either review reason.
        var remainingPriceWarning = priceWarning;
        if (raw['confidence_inferred'] == true) {
          remainingPriceWarning = remainingPriceWarning
              .replaceAll(confidenceInferredWarning, '')
              .trim();
        }
        if (raw['quantity_inferred'] == true) {
          remainingPriceWarning = remainingPriceWarning
              .replaceAll(quantityInferredWarning, '')
              .trim();
        }
        if (remainingPriceWarning.isNotEmpty &&
            !warnings.contains(remainingPriceWarning)) {
          warnings.add(remainingPriceWarning);
        }

        if (raw['stock_warning'] == true) {
          final stockWarning =
              'The requested quantity for $canonicalName exceeds recorded stock. Verify stock before saving.';
          if (!warnings.contains(stockWarning)) warnings.add(stockWarning);
        }

        final unit =
            (knownProduct['unit'] ??
                    knownProduct['unit_name'] ??
                    knownProduct['measurement_unit'] ??
                    'pcs')
                .toString();
        final barcode =
            (knownProduct['barcode'] ??
                    knownProduct['bar_code'] ??
                    knownProduct['ean'] ??
                    knownProduct['upc'] ??
                    knownProduct['sku'] ??
                    '')
                .toString()
                .trim();
        final gst = double.tryParse(
          (knownProduct['gst_percent'] ??
                  knownProduct['gst'] ??
                  knownProduct['tax_percent'] ??
                  '')
              .toString(),
        );
        final productId =
            (knownProduct['id'] ??
                    knownProduct['product_id'] ??
                    knownProduct['productId'])
                ?.toString();

        items.add(
          ParsedItem(
            name: canonicalName,
            displayName: displayName.isNotEmpty ? displayName : null,
            displayLanguage: displayLanguage.isNotEmpty
                ? displayLanguage
                : null,
            nameNeedsConfirmation: nameNeedsConfirmation,
            nameWarning: nameWarning.isNotEmpty ? nameWarning : null,
            qty: quantity,
            unit: unit,
            price: priceResolution.price!,
            confidence: confidence,
            catalogMatched: true,
            productId: productId,
            priceSource: priceResolution.source,
            barcode: barcode.isEmpty ? null : barcode,
            gst: gst,
            priceWarning: priceWarning.isEmpty ? null : priceWarning,
            quantityPriceAmbiguous: quantityPriceAmbiguous,
            // Require the shopkeeper to select this proposed line after
            // reviewing its real catalogue name, unit and price.
            isConfirmed: false,
          ),
        );
      }
    }

    if (payloadNeedsConfirmation && items.isNotEmpty) {
      const note =
          'The billing service flagged this order for confirmation. Review every item before adding it to the bill.';
      if (!warnings.contains(note)) warnings.add(note);
    }

    final clarification = (payload['clarification_question'] ?? '')
        .toString()
        .trim();
    if (payload['needs_clarification'] == true &&
        clarification.isNotEmpty &&
        !warnings.contains(clarification)) {
      warnings.insert(0, clarification);
    }
    if (items.isEmpty && warnings.isEmpty) {
      warnings.add(
        'I could not confidently match a product, quantity and price. Please select the product manually or try speaking again.',
      );
    }

    return (items: items, warnings: warnings, interpretedText: interpretedText);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_voiceLanguageManuallySelected ||
        (widget.initialLocale != null &&
            widget.initialLocale!.trim().isNotEmpty)) {
      return;
    }
    final appLanguageCode = Provider.of<LanguageProvider>(
      context,
    ).locale.languageCode;
    final preferred = _languageForCode(appLanguageCode);
    if (_selectedLang.code != preferred.code) {
      _selectedLang = preferred;
      _updateHint();
    }
  }

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _audioRecorder = audio.Record();
    _transcriptCtrl = TextEditingController();
    _selectedLang = _languageForCode(widget.initialLocale);

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    if (widget.initialText != null && widget.initialText!.trim().isNotEmpty) {
      _transcript = widget.initialText!.trim();
      _transcriptCtrl.text = _transcript;
    }

    _updateHint();

    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _toggleListening();
      });
    }
  }

  @override
  void dispose() {
    _cloudRecordingLimitTimer?.cancel();
    unawaited(_cleanupCloudRecorder());
    _transcriptCtrl.dispose();
    _pulseCtrl.dispose();
    _waveCtrl.dispose();
    for (final m in _editControllers.values) {
      m.values.forEach((c) => c.dispose());
    }
    super.dispose();
  }

  void _updateHint() {
    final hints = {
      'en-IN': '"2 kg Sugar 60, 1 Oil 150, 3 Biscuit 20"',
      'hi-IN': '"दो किलो आटा साठ, एक तेल डेढ़ सौ"',
      'ta-IN': '"2 கிலோ சர்க்கரை 60, 1 எண்ணெய் 150"',
      'te-IN': '"2 కిలో పంచదార 60, 1 నూనె 150"',
      'kn-IN': '"2 ಕಿಲೋ ಸಕ್ಕರೆ 60, 1 ಎಣ್ಣೆ 150"',
      'ml-IN': '"2 കിലോ പഞ്ചസാര 60, 1 എണ്ണ 150"',
      'mr-IN': '"दोन किलो साखर साठ, एक तेल दीडशे"',
      'bn-IN': '"2 কেজি চিনি 60, 1 তেল 150"',
      'gu-IN': '"2 કિલો ખાંડ 60, 1 તેલ 150"',
      'pa-IN': '"2 ਕਿਲੋ ਖੰਡ 60, 1 ਤੇਲ 150"',
    };
    setState(() {
      _hint = hints[_selectedLang.code] ?? hints['en-IN']!;
    });
  }

  Future<void> _toggleListening() async {
    if (_isProcessing) return;

    if (_isListening) {
      _shouldRestartListening = false;
      if (_usingCloudAudioFallback) {
        await _stopAndTranscribeCloudRecording();
        return;
      }
      await _speech.stop();
      await Future<void>.delayed(const Duration(milliseconds: 250));

      if (mounted && !_finalResultHandled && _transcript.trim().isNotEmpty) {
        final textToProcess = _transcript.trim();
        _finalResultHandled = true;
        await _doProcess(textToProcess, commit: true);
      }

      if (mounted) {
        setState(() => _isListening = false);
      }
      return;
    }

    _shouldRestartListening = false;

    // For Indian-language billing, prefer the cloud ASR path even when a
    // device locale is installed: local recognizers can return plausible but
    // incorrect code-switched product names and prices without an error.
    // English remains on-device to preserve the fast path.
    if (_selectedLang.code != 'en-IN') {
      if (kDebugMode) {
        debugPrint(
          '🎙️ [VoiceBilling] using cloud-first transcription for ${_selectedLang.code}',
        );
      }
      await _startCloudAudioFallback();
      return;
    }

    if (!_hasInitializedStt) {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (!mounted) return;

            if (!_finalResultHandled &&
                _transcript.trim().isNotEmpty &&
                !_isProcessing) {
              final textToProcess = _transcript.trim();
              _finalResultHandled = true;
              _doProcess(textToProcess, commit: true);
            }

            if (mounted) {
              setState(() => _isListening = false);
            }
          }
        },
        onError: (error) {
          if (!mounted) return;
          final errorMessage = error.errorMsg.toLowerCase();
          final languageUnsupported =
              errorMessage.contains('language') &&
              (errorMessage.contains('not supported') ||
                  errorMessage.contains('not_supported') ||
                  errorMessage.contains('unavailable') ||
                  errorMessage.contains('not installed') ||
                  errorMessage.contains('not available'));
          if (languageUnsupported) {
            setState(() => _isListening = false);
            if (kDebugMode) {
              debugPrint(
                '🎙️ [VoiceBilling] native recognizer rejected selected language; switching to cloud audio: $error',
              );
            }
            unawaited(_fallbackAfterSpeechLanguageError());
            return;
          }

          setState(() => _isListening = false);
          _showSnack(
            'Voice recognition error. Please try again.',
            isError: true,
          );
          if (kDebugMode) {
            debugPrint('🎙️ [VoiceBilling] STT error: $error');
          }
        },
      );

      if (!available) {
        if (kDebugMode) {
          debugPrint(
            '🎙️ [VoiceBilling] on-device speech recognizer unavailable; using cloud audio fallback',
          );
        }
        await _startCloudAudioFallback();
        return;
      }

      _hasInitializedStt = true;
    }

    setState(() {
      _isListening = true;
      _finalResultHandled = false;
      _transcript = '';
      _lastFinalTranscript = '';
      _lastCommittedText = '';
      _transcriptCtrl.clear();
      _parseWarnings = [];
      _interpretedText = '';
      ParsedItems = List.from(_committedItems);
    });

    final cfg = getConfig(_selectedLang.code);

    // Android/iOS speech recognition only uses languages installed in the
    // device recognizer. Do not silently let an unavailable Telugu/Tamil/etc.
    // locale fall back to the system default (often English).
    try {
      final availableLocales = await _speech.locales();
      final localeIds = availableLocales
          .map((locale) => locale.localeId)
          .toList(growable: false);
      if (localeIds.isNotEmpty &&
          !SpeechLocalePolicy.isAvailable(cfg.localeId, localeIds)) {
        if (kDebugMode) {
          debugPrint(
            '🎙️ [VoiceBilling] requested locale ${cfg.localeId} is unavailable; '
            'installed locales: ${localeIds.take(30).join(', ')}. Falling back to cloud transcription.',
          );
        }
        await _startCloudAudioFallback();
        return;
      }
      if (kDebugMode) {
        debugPrint(
          '🎙️ [VoiceBilling] listening with ${cfg.localeId}; '
          'locale list returned ${localeIds.length} entries',
        );
      }
    } catch (error) {
      // Some platform implementations cannot enumerate locales. Continue with
      // the explicit localeId; never replace it with the device default.
      if (kDebugMode) {
        debugPrint('🎙️ [VoiceBilling] locale enumeration unavailable: $error');
      }
    }

    try {
      await _speech.listen(
        localeId: cfg.localeId,
        onResult: (result) {
          if (!mounted) return;

          final raw = result.recognizedWords.trim();
          final confidence = result.confidence;
          if (raw.isNotEmpty) {
            // Mark device recognition even when the cashier manually stops
            // before the platform emits a final result.
            _usedDeviceSTTForCurrentBill = true;
          }
          if (result.finalResult && raw.isNotEmpty && !_finalResultHandled) {
            if (confidence.isFinite && confidence > 0 && confidence <= 1) {
              _sttConfidenceSamples.add(confidence);
              if (confidence < 0.8) {
                _pendingSttWarning =
                    'Speech recognition was uncertain. Check the displayed transcript, item names and quantities before confirming.';
              }
            }
          }
          final normalizedForParser = raw.isEmpty
              ? ''
              : PhoneticNormalizer.normalize(raw, _selectedLang.code);

          // Keep exactly what the recognizer heard in the editable transcript.
          // Normalization belongs in the parser pipeline, not the visible text.
          setState(() {
            _transcript = raw;
            _transcriptCtrl.text = raw;
          });

          if (normalizedForParser.isNotEmpty) {
            _lastFinalTranscript = normalizedForParser;
          }

          if (result.finalResult &&
              normalizedForParser.isNotEmpty &&
              !_finalResultHandled) {
            _finalResultHandled = true;
            _doProcess(raw, commit: true);
          }
        },
        listenFor: cfg.listenFor,
        pauseFor: cfg.pauseFor,
        partialResults: true,
        cancelOnError: true,
        listenMode: cfg.listenMode,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '🎙️ [VoiceBilling] on-device listen failed; trying cloud recording: $e',
        );
      }
      try {
        await _speech.stop();
      } catch (_) {}
      await _startCloudAudioFallback();
    }
  }

  Future<void> _fallbackAfterSpeechLanguageError() async {
    try {
      await _speech.stop();
    } catch (_) {}
    if (!mounted) return;
    await _startCloudAudioFallback();
  }

  Future<void> _startCloudAudioFallback() async {
    if (_startingCloudAudioFallback ||
        _usingCloudAudioFallback ||
        _isProcessing) {
      return;
    }
    _startingCloudAudioFallback = true;
    String? pendingPath;
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        if (mounted) {
          setState(() {
            _isListening = false;
            _usingCloudAudioFallback = false;
          });
        }
        _showSnack(
          'Microphone permission is required for cloud voice billing. Enable microphone access and try again.',
          isError: true,
        );
        return;
      }

      final directory = await getTemporaryDirectory();
      pendingPath = p.join(
        directory.path,
        'retailmind_voice_billing_${DateTime.now().microsecondsSinceEpoch}.m4a',
      );
      await _audioRecorder.start(
        path: pendingPath,
        encoder: audio.AudioEncoder.aacLc,
        bitRate: 96000,
      );
      _cloudRecordingPath = pendingPath;
      _startLevelSampling();
      if (!mounted) {
        await _stopLevelSampling();
        try {
          await _audioRecorder.stop();
          await File(pendingPath).delete();
        } catch (_) {}
        _cloudRecordingPath = null;
        return;
      }

      _usedCloudSTTForCurrentBill = true;
      _pendingSttWarning = null;
      setState(() {
        _usingCloudAudioFallback = true;
        _isListening = true;
        _finalResultHandled = false;
        _transcript = '';
        _lastFinalTranscript = '';
        _lastCommittedText = '';
        _transcriptCtrl.clear();
        _parseWarnings = [];
        _interpretedText = '';
        ParsedItems = List.from(_committedItems);
      });
      _cloudRecordingLimitTimer?.cancel();
      _cloudRecordingLimitTimer = Timer(const Duration(seconds: 55), () {
        if (!mounted || !_usingCloudAudioFallback || _isProcessing) return;
        _showSnack(
          'Recording limit reached. Transcribing your voice billing now.',
        );
        unawaited(_stopAndTranscribeCloudRecording());
      });
      _showSnack(
        'Recording for cloud ${_selectedLang.label} recognition to better capture product names and quantities. Internet is required. Tap the microphone again when you finish.',
      );
    } catch (error) {
      _cloudRecordingLimitTimer?.cancel();
      await _stopLevelSampling();
      _cloudRecordingPath = null;
      if (pendingPath != null) {
        try {
          await File(pendingPath).delete();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _isListening = false;
          _usingCloudAudioFallback = false;
        });
      }
      _showSnack(
        'Could not start voice recording. Check microphone permission and try again.',
        isError: true,
      );
      if (kDebugMode) {
        debugPrint(
          '🎙️ [VoiceBilling] cloud fallback recording failed: $error',
        );
      }
    } finally {
      _startingCloudAudioFallback = false;
    }
  }

  Future<void> _stopAndTranscribeCloudRecording() async {
    if (!_usingCloudAudioFallback || _isProcessing) return;
    _cloudRecordingLimitTimer?.cancel();
    final elapsedMs = await _stopLevelSampling();
    _shouldRestartListening = false;
    final pendingPath = _cloudRecordingPath;
    if (mounted) {
      setState(() {
        _isListening = false;
        _usingCloudAudioFallback = false;
        _isProcessing = true;
      });
    }

    String? recordingPath = pendingPath;
    try {
      recordingPath = await _audioRecorder.stop() ?? pendingPath;
      _cloudRecordingPath = null;
      if (recordingPath == null || !await File(recordingPath).exists()) {
        throw StateError(
          'The voice recording could not be saved. Please try again.',
        );
      }
      final recordingFile = File(recordingPath);
      if (await recordingFile.length() == 0) {
        throw StateError('No audio was captured. Please speak and try again.');
      }
      final activity = _audioLevelGate.evaluate(elapsedMs: elapsedMs);
      if (!activity.hasSignal) {
        if (kDebugMode) {
          debugPrint(
            '🎙️ [VoiceBilling] audio level gate rejected clip: '
            'reason=${activity.reason.name} activeMs=${activity.activeMs} '
            'peakDb=${activity.peakDb}',
          );
        }
        throw StateError(
          _voiceBillingLabel(
            'No items were identified. Try again or enter the items manually.',
          ),
        );
      }

      final audioFile = await http.MultipartFile.fromPath(
        'audio',
        recordingPath,
        filename: p.basename(recordingPath),
        contentType: http_parser.MediaType('audio', 'mp4'),
      );
      final response = await ApiClient.postMultipart(
        ApiClient.voiceBillingAudioEndpoint,
        {'language_code': _selectedLang.code},
        files: [audioFile],
        timeout: const Duration(seconds: 90),
      );
      final responseText = await response.stream.bytesToString();
      dynamic responseBody;
      try {
        responseBody = jsonDecode(responseText);
      } catch (_) {
        responseBody = null;
      }

      final parsed = _parseGroqResponseBody(response.statusCode, responseBody);
      if (responseBody is! Map) {
        throw const FormatException('Invalid voice-billing audio response.');
      }
      final payload = Map<String, dynamic>.from(responseBody);
      final transcript = (payload['transcript'] ?? '').toString().trim();
      if (transcript.isEmpty) {
        throw StateError('No clear speech was detected. Please record again.');
      }

      final phoneticTranscript = PhoneticNormalizer.normalize(
        transcript,
        _selectedLang.code,
      );
      // Learned pronunciations are now applied server-side using aliases scoped
      // to the authenticated shop. Do not apply device-wide aliases here: the
      // same tablet may be used by multiple shops.
      final cleanTranscript =
          RomanIndianVoiceNormalizer.normalizeSpokenScalePhrases(
            phoneticTranscript,
          );
      var parsedResult = parsed;
      // The audio endpoint already produced a draft. Re-run the text parser
      // only when deterministic number normalization changed the transcript.
      if (cleanTranscript != phoneticTranscript) {
        parsedResult = await _parseWithGroq(cleanTranscript);
      }
      parsedResult = _reviewScaleNormalizedResult(
        transcriptBeforeNormalization: phoneticTranscript,
        normalizedTranscript: cleanTranscript,
        aiItems: parsedResult.items,
        aiWarnings: parsedResult.warnings,
        interpretedText: parsedResult.interpretedText,
      );

      if (!mounted) return;
      _clearEditControllers();
      if (parsedResult.items.isEmpty) {
        setState(() {
          _transcript = transcript;
          _transcriptCtrl.text = transcript;
          _lastFinalTranscript = cleanTranscript;
          _lastPreviewItems = const [];
          _parseWarnings = parsedResult.warnings;
          _interpretedText = parsedResult.interpretedText;
          _isProcessing = false;
        });
        _showSnack(
          parsedResult.warnings.isNotEmpty
              ? parsedResult.warnings.first
              : 'I could not confidently identify bill items. Please review the transcript.',
          isError: true,
        );
      } else {
        setState(() {
          _lastPreviewItems = List<ParsedItem>.from(parsedResult.items);
          _parseWarnings = parsedResult.warnings;
          _interpretedText = parsedResult.interpretedText;
          _committedItems = _mergeParsedItems(
            _committedItems,
            parsedResult.items,
          );
          ParsedItems = List<ParsedItem>.from(_committedItems);
          _lastFinalTranscript = cleanTranscript;
          _lastCommittedText = cleanTranscript;
          _transcript = transcript;
          _transcriptCtrl.text = transcript;
          _isProcessing = false;
        });
        _showSnack(
          'Detected ${parsedResult.items.length} item${parsedResult.items.length == 1 ? '' : 's'}. Review before adding to the bill.',
        );
      }
    } catch (error, stackTrace) {
      final detail = error
          .toString()
          .replaceFirst(RegExp(r'^(?:Bad state|Exception):\s*'), '')
          .trim();
      final message = detail.isNotEmpty
          ? detail
          : 'Cloud voice recognition failed. Check your internet connection and try again.';
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isListening = false;
          _usingCloudAudioFallback = false;
          _parseWarnings = [message];
        });
        _showSnack(message, isError: true);
      }
      if (kDebugMode) {
        debugPrint('🎙️ [VoiceBilling] cloud transcription failed: $error');
        debugPrint(stackTrace.toString());
      }
    } finally {
      _cloudRecordingPath = null;
      if (recordingPath != null) {
        try {
          await File(recordingPath).delete();
        } catch (_) {}
      }
    }
  }

  void _startLevelSampling() {
    _audioLevelGate.reset();
    _levelSampleInFlight = null;
    _cloudRecordingClock = Stopwatch()..start();
    _levelSampleTimer?.cancel();
    _levelSampleTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_levelSampleInFlight != null) return;
      final sample = _readAudioLevel();
      _levelSampleInFlight = sample;
      unawaited(
        sample.whenComplete(() {
          if (identical(_levelSampleInFlight, sample)) {
            _levelSampleInFlight = null;
          }
        }),
      );
    });
  }

  Future<void> _readAudioLevel() async {
    try {
      final amplitude = await _audioRecorder.getAmplitude();
      _audioLevelGate.addSample(
        amplitude.current,
        elapsedMs: _cloudRecordingClock?.elapsedMilliseconds ?? 0,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('🎙️ [VoiceBilling] microphone level sample failed: $error');
      }
    }
  }

  Future<int> _stopLevelSampling() async {
    _levelSampleTimer?.cancel();
    _levelSampleTimer = null;
    final clock = _cloudRecordingClock;
    clock?.stop();
    final inFlight = _levelSampleInFlight;
    if (inFlight != null) await inFlight;
    _levelSampleInFlight = null;
    _cloudRecordingClock = null;
    return clock?.elapsedMilliseconds ?? 0;
  }

  Future<void> _cleanupCloudRecorder() async {
    _cloudRecordingLimitTimer?.cancel();
    await _stopLevelSampling();
    final path = _cloudRecordingPath;
    _cloudRecordingPath = null;
    try {
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }
    } catch (_) {}
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    try {
      await Future<void>.sync(() => _audioRecorder.dispose());
    } catch (_) {}
  }

  ({List<ParsedItem> items, List<String> warnings, String interpretedText})
  _reviewScaleNormalizedResult({
    required String transcriptBeforeNormalization,
    required String normalizedTranscript,
    required List<ParsedItem> aiItems,
    required List<String> aiWarnings,
    required String interpretedText,
  }) {
    if (transcriptBeforeNormalization.trim() == normalizedTranscript.trim()) {
      return (
        items: aiItems,
        warnings: aiWarnings,
        interpretedText: interpretedText,
      );
    }

    const reviewWarning =
        'A spoken hundred-scale amount was normalized. Verify the product and price before adding it to the bill.';
    return (
      items: aiItems,
      warnings: <String>[
        ...aiWarnings,
        if (!aiWarnings.contains(reviewWarning)) reviewWarning,
      ],
      interpretedText: interpretedText,
    );
  }

  Future<void> _doProcess(String text, {bool commit = false}) async {
    if (text.trim().isEmpty) return;
    if (_isProcessing && !commit) return;

    if (mounted) {
      setState(() => _isProcessing = true);
    }

    try {
      var clean = PhoneticNormalizer.normalize(text.trim(), _selectedLang.code);

      // Do not apply device-wide learned aliases to a shop's transcript.
      // Confirmed shop aliases are expanded by the authenticated backend parser.
      // Repair numbers the recogniser spelled by sound (Telugu "రేణు ఉందలు"
      // = 200) before the AI sees them. Every repair is reported below so the
      // shopkeeper verifies it; ordinary words are never converted.
      final numberRepair = IndicNumberRepair.repair(clean, _selectedLang.code);
      clean = numberRepair.text;
      final repairNotes = <String>[
        for (final r in numberRepair.repairs)
          'Spoken amount "${r.heard}" was read as ${r.value}. Please verify.',
      ];
      final transcriptBeforeScaleNormalization = clean;
      clean = RomanIndianVoiceNormalizer.normalizeSpokenScalePhrases(clean);

      List<ParsedItem> items;
      List<String> warnings;
      var interpretedText = '';
      try {
        // Groq translates/interprets the selected Indian language and resolves
        // each item only against this shop's authenticated product catalog.
        // This is a draft-only call; saving the sale remains a separate action.
        final groqResult = await _parseWithGroq(clean);
        final correctedResult = _reviewScaleNormalizedResult(
          transcriptBeforeNormalization: transcriptBeforeScaleNormalization,
          normalizedTranscript: clean,
          aiItems: groqResult.items,
          aiWarnings: groqResult.warnings,
          interpretedText: groqResult.interpretedText,
        );
        items = correctedResult.items;
        warnings = correctedResult.warnings;
        interpretedText = correctedResult.interpretedText;
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '🎙️ [VoiceBilling] cloud service unavailable or returned error: $error',
          );
        }
        items = <ParsedItem>[];
        warnings = <String>[
          if (error is VoiceBillingApiException && error.message.isNotEmpty)
            error.message
          else
            'Cloud voice billing is unavailable. Check your internet connection and try again.',
          'No voice items were added. Retry online or enter the sale manually.',
        ];
        interpretedText = '';
      }

      final speechWarning = _pendingSttWarning;
      if (speechWarning != null &&
          speechWarning.isNotEmpty &&
          !warnings.contains(speechWarning)) {
        warnings = <String>[...warnings, speechWarning];
      }
      _pendingSttWarning = null;
      if (repairNotes.isNotEmpty) {
        warnings = <String>[
          ...warnings,
          ...repairNotes.where((note) => !warnings.contains(note)),
        ];
      }
      _parseWarnings = warnings;
      _interpretedText = interpretedText;
      _lastPreviewItems = List<ParsedItem>.from(items);
      _clearEditControllers();

      if (commit) {
        _committedItems = _mergeParsedItems(_committedItems, items);
        ParsedItems = List<ParsedItem>.from(_committedItems);
        _lastFinalTranscript = clean;
        // Keep the shopkeeper's original words visible; the cleaned string is
        // used only for parsing and learned corrections.
        _transcript = text.trim();
        _transcriptCtrl.text = text.trim();

        if (_committedItems.isEmpty) {
          _showSnack(
            warnings.isNotEmpty
                ? warnings.first
                : 'I could not understand that bill.',
            isError: true,
          );
        } else {
          HapticFeedback.mediumImpact();
          _showSnack(
            'Detected ${_committedItems.length} item${_committedItems.length == 1 ? '' : 's'}. Review before adding to the bill.',
          );
        }
      } else {
        if (items.isNotEmpty) {
          HapticFeedback.selectionClick();
        }
        ParsedItems = List<ParsedItem>.from(items);
        if (items.isEmpty && warnings.isNotEmpty) {
          _showSnack(warnings.first, isError: true);
        }
      }

      if (mounted) {
        setState(() => _isProcessing = false);
      }
    } catch (e, stackTrace) {
      _pendingSttWarning = null;
      final detail = e.toString().replaceFirst(RegExp(r'^(?:Bad state|Exception):\\s*'), '').trim();
      final message = detail.isNotEmpty
          ? detail
          : 'Voice processing failed. Please retry.';
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _parseWarnings = [message];
        });
        _showSnack(message, isError: true);
      }
      if (kDebugMode) {
        debugPrint('🎙️ [VoiceBilling] processing failed: $e');
        debugPrint(stackTrace.toString());
      }
    }
  }

  List<ParsedItem> _mergeParsedItems(
    List<ParsedItem> existingItems,
    List<ParsedItem> incomingItems,
  ) {
    final merged = <ParsedItem>[...existingItems];

    for (final item in incomingItems) {
      final idx = merged.indexWhere(
        (current) => VoiceBillingSafetyPolicy.canMerge(
          currentName: current.name,
          currentUnit: current.unit,
          currentPrice: current.price,
          currentPriceSource: current.priceSource,
          incomingName: item.name,
          incomingUnit: item.unit,
          incomingPrice: item.price,
          incomingPriceSource: item.priceSource,
        ),
      );

      if (idx < 0) {
        merged.add(item);
        continue;
      }

      final current = merged[idx];
      merged[idx] = ParsedItem(
        name: current.name,
        displayName: current.displayName ?? item.displayName,
        displayLanguage: current.displayLanguage ?? item.displayLanguage,
        nameNeedsConfirmation:
            current.nameNeedsConfirmation || item.nameNeedsConfirmation,
        nameWarning: current.nameWarning ?? item.nameWarning,
        qty: current.qty + item.qty,
        unit: current.unit.isNotEmpty ? current.unit : item.unit,
        price: item.price > 0 ? item.price : current.price,
        confidence: current.confidence > item.confidence
            ? current.confidence
            : item.confidence,
        catalogMatched: current.catalogMatched || item.catalogMatched,
        priceSource: item.price > 0 ? item.priceSource : current.priceSource,
        barcode: current.barcode ?? item.barcode,
        productId: current.productId ?? item.productId,
        gst: current.gst ?? item.gst,
        priceWarning: current.priceWarning ?? item.priceWarning,
        quantityPriceAmbiguous:
            current.quantityPriceAmbiguous || item.quantityPriceAmbiguous,
        // A merged row requires review if either contributing row was unconfirmed.
        isConfirmed: current.isConfirmed && item.isConfirmed,
      );
    }

    return merged;
  }

  /// Final billing safety gate.
  ///
  /// The NLP parser remains permissive for preview. Before anything reaches
  /// the actual bill we require:
  /// - positive quantity
  /// - either explicit cashier confirmation, a catalog match, or solid confidence
  /// - canonicalization through the store catalog whenever available
  /// Price may remain blank when the catalog has no price so the normal bill
  /// editor can request it explicitly before the sale is saved.
  List<ParsedItem> _finalizeBillingItems(List<ParsedItem> candidates) {
    final safe = <ParsedItem>[];
    var rejectedCount = 0;

    for (final item in candidates) {
      if (item.name.trim().isEmpty ||
          !item.qty.isFinite ||
          item.qty <= 0 ||
          !item.price.isFinite ||
          item.price <= 0) {
        rejectedCount++;
        continue;
      }

      // Only catalogue-backed products may carry a product ID or deduct stock.
      // A cashier-reviewed, positively-priced custom line is nevertheless a
      // valid invoice line; it remains explicitly untracked.
      final knownProduct = item.productId != null && item.productId!.isNotEmpty
          ? _findKnownProductById(item.productId!)
          : _findKnownProduct(item.name);
      if (knownProduct == null) {
        final validCustomLine =
            !item.catalogMatched &&
            item.productId == null &&
            (item.priceSource == 'spoken' || item.priceSource == 'manual') &&
            item.name.trim().isNotEmpty &&
            item.qty.isFinite &&
            item.qty > 0 &&
            item.price.isFinite &&
            item.price > 0;
        if (!validCustomLine) {
          rejectedCount++;
          final warning = item.price <= 0
              ? 'Enter a positive selling price for "${item.name}" before adding it to the bill.'
              : 'Review "${item.name}" and its price before adding it as a custom bill item.';
          if (!_parseWarnings.contains(warning)) _parseWarnings.add(warning);
          continue;
        }

        safe.add(
          ParsedItem(
            name: item.name.trim(),
            qty: item.qty,
            unit: item.unit.trim().isEmpty ? 'pc' : item.unit.trim(),
            price: item.price,
            confidence: item.confidence,
            catalogMatched: false,
            productId: null,
            priceSource: item.priceSource,
            // Do not attach an arbitrary barcode or catalogue GST to an
            // untracked item. Its price is an explicitly reviewed bill price.
            priceWarning:
                item.priceWarning ??
                'Custom bill item: no inventory stock will be deducted.',
            isConfirmed: true,
          ),
        );
        continue;
      }

      final canonicalName =
          (knownProduct['product_name'] ??
                  knownProduct['name'] ??
                  knownProduct['productName'] ??
                  knownProduct['itemName'] ??
                  '')
              .toString()
              .trim();
      if (canonicalName.isEmpty) {
        rejectedCount++;
        continue;
      }

      final catalogPrice = double.tryParse(
        (knownProduct['unit_price'] ??
                knownProduct['selling_price'] ??
                knownProduct['sale_price'] ??
                knownProduct['price'] ??
                '')
            .toString(),
      );
      // Preserve speech-derived amounts through finalization. The cashier
      // still reviews the mismatch warning and can explicitly edit the price.
      final finalPrice = VoiceBillingPricePolicy.resolveFinalPrice(
        priceSource: item.priceSource,
        itemPrice: item.price,
        cataloguePrice: catalogPrice,
      );
      if (!finalPrice.isFinite || finalPrice <= 0) {
        rejectedCount++;
        continue;
      }

      final productId =
          (knownProduct['id'] ??
                  knownProduct['product_id'] ??
                  knownProduct['productId'])
              ?.toString();
      final unit =
          (knownProduct['unit'] ??
                  knownProduct['unit_name'] ??
                  knownProduct['measurement_unit'] ??
                  item.unit)
              .toString();
      final barcode =
          (knownProduct['barcode'] ??
                  knownProduct['bar_code'] ??
                  knownProduct['sku'] ??
                  item.barcode ??
                  '')
              .toString()
              .trim();

      safe.add(
        ParsedItem(
          name: canonicalName,
          qty: item.qty,
          unit: unit,
          price: finalPrice,
          confidence: item.confidence,
          catalogMatched: true,
          productId: productId ?? item.productId,
          priceSource: item.priceSource,
          barcode: barcode.isEmpty ? null : barcode,
          gst: double.tryParse(
            (knownProduct['gst_percent'] ??
                    knownProduct['gst'] ??
                    knownProduct['tax_percent'] ??
                    '')
                .toString(),
          ),
          priceWarning: item.priceWarning,
          isConfirmed: true,
        ),
      );
    }

    if (rejectedCount > 0 && kDebugMode) {
      debugPrint(
        '🎙️ [VOICE] Final billing gate rejected ${rejectedCount} invalid or unverified item(s)',
      );
    }
    return safe;
  }

  void _confirmOrder() {
    final pendingVoiceAliasCorrections = <Map<String, dynamic>>[];
    final seenAliasCorrections = <String>{};
    for (int i = 0; i < ParsedItems.length; i++) {
      final m = _editControllers[i];
      if (m == null) continue;

      final newQty =
          double.tryParse(m['qty']!.text.trim()) ?? ParsedItems[i].qty;
      final newPrice =
          double.tryParse(m['price']!.text.trim()) ?? ParsedItems[i].price;
      final editedName = m['name']!.text.trim();
      final originalName = ParsedItems[i].name;

      if (ParsedItems[i].isConfirmed &&
          editedName.isNotEmpty &&
          editedName.toLowerCase() != originalName.toLowerCase()) {
        final alias = originalName.trim();
        final canonicalName = editedName.trim();
        final genericNames = {
          'item',
          'product',
          'unknown',
          'unknown item',
          'unmatched product',
          'unknown product',
        };
        final dedupeKey =
            '${alias.toLowerCase()}::${canonicalName.toLowerCase()}';
        if (alias.isNotEmpty &&
            canonicalName.isNotEmpty &&
            !genericNames.contains(alias.toLowerCase()) &&
            seenAliasCorrections.add(dedupeKey)) {
          pendingVoiceAliasCorrections.add({
            'alias_text': alias,
            'product_name': canonicalName,
            'original_confidence': ParsedItems[i].confidence,
          });
        }
      }

      ParsedItems[i] = ParsedItem(
        name: editedName.isEmpty ? originalName : editedName,
        qty: newQty,
        unit: ParsedItems[i].unit,
        price: newPrice,
        confidence: ParsedItems[i].confidence,
        catalogMatched: ParsedItems[i].catalogMatched,
        priceSource: (newPrice - ParsedItems[i].price).abs() >= 0.01
            ? 'manual'
            : ParsedItems[i].priceSource,
        barcode: editedName.toLowerCase() == originalName.toLowerCase()
            ? ParsedItems[i].barcode
            : null,
        productId: editedName.toLowerCase() == originalName.toLowerCase()
            ? ParsedItems[i].productId
            : null,
        gst: editedName.toLowerCase() == originalName.toLowerCase()
            ? ParsedItems[i].gst
            : null,
        priceWarning: ParsedItems[i].priceWarning,
        isConfirmed:
            ParsedItems[i].isConfirmed &&
            editedName.isNotEmpty &&
            newQty.isFinite &&
            newQty > 0,
      );
    }

    final selectedItems = ParsedItems.where(
      (item) => item.isConfirmed,
    ).toList();
    if (selectedItems.isEmpty) {
      _showSnack(
        'Select at least one reviewed item before adding it to the bill.',
        isError: true,
      );
      return;
    }

    final uniqueItems = _mergeParsedItems(const [], selectedItems);
    final confirmed = _finalizeBillingItems(uniqueItems);

    if (confirmed.isEmpty) {
      _showSnack(
        _parseWarnings.isNotEmpty
            ? _parseWarnings.first
            : 'No verified items were selected. Check the product names and prices.',
        isError: true,
      );
      if (mounted) setState(() {});
      return;
    }

    final avgConfidence = confirmed.isEmpty
        ? 0.0
        : confirmed.map((e) => e.confidence).reduce((a, b) => a + b) /
              confirmed.length;

    final confirmedNames = confirmed
        .map((item) => item.name.trim().toLowerCase())
        .toSet();
    for (final correction in pendingVoiceAliasCorrections) {
      final productName = (correction['product_name'] ?? '').trim();
      if (!confirmedNames.contains(productName.toLowerCase())) continue;
      final aliasText = (correction['alias_text'] ?? '').toString().trim();
      final originalConfidence =
          (correction['original_confidence'] as num?)?.toDouble() ?? 0.0;
      unawaited(
        VoiceFeedbackLearningService.recordCorrection(
          originalTranscript: aliasText,
          correctedItemName: productName,
          languageCode: _selectedLang.code,
          originalConfidence: originalConfidence,
        ),
      );
      unawaited(
        _recordShopVoiceAlias(
          aliasText: aliasText,
          correctedProductName: productName,
        ),
      );
    }

    final averageSttConfidence = _sttConfidenceSamples.isEmpty
        ? null
        : _sttConfidenceSamples.reduce((a, b) => a + b) /
              _sttConfidenceSamples.length;
    final recognitionSource =
        _usedCloudSTTForCurrentBill && _usedDeviceSTTForCurrentBill
        ? 'mixed'
        : _usedCloudSTTForCurrentBill
        ? 'cloud'
        : _usedDeviceSTTForCurrentBill
        ? 'device'
        : 'manual';

    VoiceFeedbackLearningService.recordAccuracyMetrics(
      languageCode: _selectedLang.code,
      usedCloudSTT: _usedCloudSTTForCurrentBill,
      sttConfidence: averageSttConfidence,
      nlpConfidence: avgConfidence,
      recognitionSource: recognitionSource,
      itemsCorrect: confirmed.length,
      itemsTotal: ParsedItems.length,
    );

    widget.onOrderParsed(confirmed.map((e) => e.toMap()).toList());
    _showSnack(
      '✅ ${confirmed.length} item${confirmed.length == 1 ? '' : 's'} added to bill.',
    );

    if (mounted) {
      setState(() {
        ParsedItems = [];
        _committedItems = [];
        _lastPreviewItems = [];
        _parseWarnings = [];
        _interpretedText = '';
        _transcript = '';
        _transcriptCtrl.clear();
        _sttConfidenceSamples.clear();
        _usedCloudSTTForCurrentBill = false;
        _usedDeviceSTTForCurrentBill = false;
        _pendingSttWarning = null;
        _clearEditControllers();
      });
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: _localizedMessage(msg),
        backgroundColor: isError ? Colors.deepOrange : const Color(0xFF00C853),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
      ),
    );
  }

  static const Map<String, Map<String, String>> _itemNameLocal = {
    'te': {
      'sugar': 'పంచదార',
      'rice': 'బియ్యం',
      'oil': 'నూనె',
      'salt': 'ఉప్పు',
      'milk': 'పాలు',
      'dal': 'పప్పు',
      'egg': 'గుడ్డు',
      'onion': 'ఉల్లిపాయ',
      'tomato': 'టమాటా',
      'potato': 'బంగాళదుంప',
      'tea': 'టీ',
      'coffee': 'కాఫీ',
      'biryani': 'బిరియాని',
      'chicken': 'చికెన్',
      'mutton': 'మటన్',
      'wheat flour': 'గోధుమ పిండి',
      'soap': 'సబ్బు',
      'biscuit': 'బిస్కెట్',
    },
    'hi': {
      'sugar': 'चीनी',
      'rice': 'चावल',
      'oil': 'तेल',
      'salt': 'नमक',
      'milk': 'दूध',
      'dal': 'दाल',
      'egg': 'अंडा',
      'onion': 'प्याज़',
      'tomato': 'टमाटर',
      'potato': 'आलू',
      'tea': 'चाय',
      'coffee': 'कॉफ़ी',
      'biryani': 'बिरयानी',
      'chicken': 'चिकन',
      'mutton': 'मटन',
      'wheat flour': 'आटा',
      'soap': 'साबुन',
      'biscuit': 'बिस्कुट',
    },
    'ta': {
      'sugar': 'சர்க்கரை',
      'rice': 'அரிசி',
      'oil': 'எண்ணெய்',
      'salt': 'உப்பு',
      'milk': 'பால்',
      'dal': 'பருப்பு',
      'egg': 'முட்டை',
      'onion': 'வெங்காயம்',
      'tomato': 'தக்காளி',
      'potato': 'உருளைக்கிழங்கு',
      'tea': 'தேநீர்',
      'coffee': 'காபி',
      'biryani': 'பிரியாணி',
      'chicken': 'சிக்கன்',
      'mutton': 'மட்டன்',
      'wheat flour': 'கோதுமை மாவு',
      'soap': 'சோப்பு',
      'biscuit': 'பிஸ்கட்',
    },
  };

  static const Map<String, List<String>> _warningTemplates = {
    'te': [
      '"{name}" ఈ దుకాణ కేటలాగ్‌లో లేదు. దీన్ని స్టాక్ తగ్గించకుండా కస్టమ్ వస్తువుగా బిల్ చేయవచ్చు; పేరు, ధర సరిచూడండి.',
      '"{name}" ఈ దుకాణ కేటలాగ్‌లో లేదు, ధర కూడా గుర్తించలేదు. పేరు సరిచూసి అమ్మకం ధర నమోదు చేయండి; స్టాక్ తగ్గదు.',
      'దయచేసి "{name}" మళ్లీ చెప్పండి లేదా చేతితో ఎంచుకోండి; దీన్ని సురక్షితంగా ధృవీకరించలేకపోయాను.',
    ],
    'hi': [
      '"{name}" इस दुकान की सूची में नहीं है। इसे स्टॉक घटाए बिना कस्टम आइटम के रूप में बिल किया जा सकता है; नाम और कीमत जाँचें।',
      '"{name}" इस दुकान की सूची में नहीं है और कीमत भी नहीं मिली। नाम जाँचकर बिक्री मूल्य दर्ज करें; स्टॉक नहीं घटेगा।',
      'कृपया "{name}" दोबारा बोलें या हाथ से चुनें; मैं इसे सुरक्षित रूप से सत्यापित नहीं कर सका।',
    ],
  };

  final Map<String, String> _serverLocalNames = <String, String>{};

  String? _localizeWarningOffline(String warning) {
    final templates = _warningTemplates[_selectedDisplayLocale.languageCode];
    if (templates == null) return null;
    final patterns = <RegExp>[
      RegExp(
        r'^"(.+)" is not in this shop catalogue\. It can be billed as a custom item with no stock deduction; verify its name and price\.$',
      ),
      RegExp(
        r'^"(.+)" is not in this shop catalogue and no price was detected\. Review the name and enter a selling price; no stock will be deducted\.$',
      ),
      RegExp(
        r'^Please repeat or manually select "(.+)"; I could not safely verify it\.$',
      ),
    ];
    final source = warning.trim();
    for (var i = 0; i < patterns.length; i++) {
      final match = patterns[i].firstMatch(source);
      if (match != null && i < templates.length) {
        final name = _localizedItemName(match.group(1)!.trim());
        return templates[i].replaceAll('{name}', name);
      }
    }
    return null;
  }

  String _localizedItemName(
    String name, {
    String? productId,
    String? languageCode,
  }) {
    final lang = languageCode ?? _selectedDisplayLocale.languageCode;
    final cacheKey = '${productId ?? name.toLowerCase()}_$lang';
    return _serverLocalNames[cacheKey] ??
        _itemNameLocal[lang]?[name.toLowerCase()] ??
        VoiceBillingDisplay.productName(name, lang) ??
        name;
  }

  Widget _localizedMessage(
    String message, {
    TextStyle? style,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    final warning = _localizeWarningOffline(message);
    final item = _localizedItemName(message);
    if (warning != null || item != message) {
      return Text(
        warning ?? item,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      );
    }
    return LiveTranslatedText(
      message,
      locale: _selectedDisplayLocale,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _isListening
              ? const Color(0xFF10B981).withValues(
                  alpha: 0.6,
                ) // Brand Emerald active listening border
              : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF334155).withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          _buildLanguageSelector(),
          Container(height: 1, color: const Color(0xFFE5E7EB)),
          GuidedDictationExclusion(child: _buildTranscriptBox()),
          _buildMicButton(),
          if (ParsedItems.isNotEmpty ||
              _parseWarnings.isNotEmpty ||
              _interpretedText.trim().isNotEmpty) ...[
            const Divider(color: Color(0xFFE2E8F0), height: 1),
            GuidedDictationExclusion(child: _buildParsedItems()),
            if (ParsedItems.isNotEmpty) _buildConfirmBar(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          Container(
            padding: AppSpacing.paddingXs,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF0F172A),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  _voiceBillingLabel('AI Voice Billing'),
                  locale: _selectedDisplayLocale,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF0F172A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                LiveTranslatedText(
                  _voiceBillingLabel('Speak naturally. Review before billing.'),
                  locale: _selectedDisplayLocale,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF64748B),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Live indicator
          if (_isListening || _isProcessing)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _isListening
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _isListening
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFFC7D2FE),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiveVoiceEqualizer(
                    active: true,
                    barCount: 4,
                    maxHeight: 13,
                    minHeight: 4,
                    barWidth: 2.2,
                    spacing: 1.8,
                    primaryColor: _isListening
                        ? const Color(0xFF059669)
                        : const Color(0xFF4F46E5),
                    secondaryColor: _isListening
                        ? const Color(0xFF14B8A6)
                        : const Color(0xFF0D9488),
                  ),
                  const SizedBox(width: 6),
                  LiveTranslatedText(
                    _isListening
                        ? _voiceBillingLabel('Listening')
                        : _voiceBillingLabel('Detecting items…'),
                    locale: _selectedDisplayLocale,
                    style: GoogleFonts.inter(
                      color: _isListening
                          ? const Color(0xFF059669)
                          : const Color(0xFF4F46E5),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBlinkDot() {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (_, __) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(
            const Color(0xFFFF3D71),
            Colors.transparent,
            _pulseCtrl.value,
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageSelector() {
    return SizedBox(
      height: 42,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        itemCount: _languages.length,
        itemBuilder: (_, i) {
          final lang = _languages[i];
          final selected = lang.code == _selectedLang.code;
          return GestureDetector(
            onTap: () {
              setState(() {
                _voiceLanguageManuallySelected = true;
                _selectedLang = lang;
              });
              _updateHint();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.only(right: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF4F46E5) : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF4F46E5)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiveTranslatedText(
                    lang.flag,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(width: 5),
                  LiveTranslatedText(
                    lang.label,
                    style: GoogleFonts.inter(
                      color: selected
                          ? Colors.white
                          : const Color(0xFF475569),
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTranscriptBox() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.button),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.record_voice_over_rounded,
                  size: 16,
                  color: Color(0xFF4F46E5),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: LiveTranslatedText(
                    _voiceBillingLabel('What I heard'),
                    locale: _selectedDisplayLocale,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF374151),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (!_isListening &&
                    _transcriptCtrl.text.isNotEmpty &&
                    !_isProcessing)
                  TextButton(
                    onPressed: () => _doProcess(_transcriptCtrl.text),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF4F46E5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: LiveTranslatedText(
                      _voiceBillingLabel('Process'),
                      locale: _selectedDisplayLocale,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Stack(
                alignment: Alignment.topLeft,
                children: [
                  if (_transcriptCtrl.text.trim().isEmpty)
                    SpokenLanguageTypewriter(
                      text: _spokenPlaceholderText,
                      loop: !_isListening && !_isProcessing,
                      msPerGlyph: _isListening || _isProcessing ? 28 : 46,
                      style: GoogleFonts.inter(
                        color: const Color(0xFF94A3B8),
                        fontStyle: FontStyle.italic,
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  TextField(
                    controller: _transcriptCtrl,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF111827),
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      hintText: '',
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    maxLines: null,
                    onChanged: (val) {
                      _transcript = val;
                      setState(() {});
                    },
                    onSubmitted: (val) {
                      _doProcess(val);
                    },
                  ),
                ],
              ),
            ),
            if (_isListening ||
                _isProcessing ||
                _liveSpokenPreview.isNotEmpty) ...[
              SizedBox(height: AppSpacing.xs),
              SpokenLanguageTypewriter(
                text: _liveSpokenPreview.isNotEmpty
                    ? '${_voiceBillingLabel('Translating into your language')}: $_liveSpokenPreview'
                    : _voiceBillingLabel('Translating into your language'),
                loop: _liveSpokenPreview.isEmpty && _isListening,
                msPerGlyph: 30,
                maxLines: 2,
                style: GoogleFonts.inter(
                  color: const Color(0xFF2563EB),
                  fontSize: 11.5,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (_transcriptCtrl.text.trim().isNotEmpty)
              LanguageDetectionVisualizer(
                transcript: _transcriptCtrl.text,
                selectedLocale: _selectedLang.code,
                parsedItems: ParsedItems.map((item) => item.toMap()).toList(),
                isListening: _isListening,
              ),
            const SizedBox(height: 7),
            LiveTranslatedText(
              _voiceBillingLabel(
                'Your recognized speech stays here. Review detected items and warnings before adding to the bill.',
              ),
              locale: _selectedDisplayLocale,
              style: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMicButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: AnimatedMicButton(
          listening: _isListening,
          processing: _isProcessing,
          onTap: _isProcessing ? null : _toggleListening,
        ),
      ),
    );
  }

  Widget _buildParsedItems() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_parseWarnings.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: Color(0xFFD97706),
                    ),
                    SizedBox(width: AppSpacing.xs),
                    LiveTranslatedText(
                      _voiceBillingLabel('Please verify'),
                      locale: _selectedDisplayLocale,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._parseWarnings
                    .take(3)
                    .map(
                      (warning) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '• ',
                              style: TextStyle(color: Color(0xFF92400E)),
                            ),
                            Expanded(
                              child: OfflineFirstText(
                                warning,
                                kind: DisplayKind.warning,
                                locale: _selectedDisplayLocale,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  height: 1.35,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        if (_interpretedText.trim().isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(
                color: const Color(0xFF6366F1).withValues(alpha: 0.24),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.translate_rounded,
                  size: 17,
                  color: Color(0xFF4F46E5),
                ),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        _voiceBillingLabel('AI understood:'),
                        locale: _selectedDisplayLocale,
                        style: GoogleFonts.inter(
                          color: const Color(0xFF3730A3),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppLocalization.translateText(
                          _interpretedText,
                          languageCode: _selectedDisplayLocale.languageCode,
                        ),
                        locale: _selectedDisplayLocale,
                        style: GoogleFonts.inter(
                          color: const Color(0xFF3730A3),
                          fontSize: 11.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: LiveTranslatedText(
            _voiceBillingLabel('DETECTED ITEMS'),
            locale: _selectedDisplayLocale,
            style: GoogleFonts.rajdhani(
              color: const Color(0xFF42A5F5),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),
        if (ParsedItems.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: LiveTranslatedText(
              _voiceBillingLabel(
                'No items were identified. Try again or enter the items manually.',
              ),
              locale: _selectedDisplayLocale,
              style: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
        ...ParsedItems.asMap().entries.map(
          (e) => _buildItemCard(e.key, e.value, key: ObjectKey(e.value)),
        ),
      ],
    );
  }

  Future<void> _editDetectedItemName(int index) async {
    if (index < 0 || index >= ParsedItems.length) return;
    final nameController = _editControllers[index]?['name'];
    if (nameController == null) return;

    // The edit control intentionally edits the original/catalogue spelling.
    // The card itself shows LiveTranslatedText, so display localization never
    // changes the product name used for catalogue matching or stock deduction.
    final editor = TextEditingController(text: nameController.text);
    final updatedName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: LiveTranslatedText(
          _voiceBillingLabel('Edit original product name'),
          locale: _selectedDisplayLocale,
        ),
        content: TextField(
          controller: editor,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: _voiceBillingLabel('Original catalogue name'),
            helperText: _voiceBillingLabel(
              'Keep the catalogue name to deduct stock correctly.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: LiveTranslatedText(
              _voiceBillingLabel('Cancel'),
              locale: _selectedDisplayLocale,
            ),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(editor.text.trim()),
            child: LiveTranslatedText(
              _voiceBillingLabel('Save name'),
              locale: _selectedDisplayLocale,
            ),
          ),
        ],
      ),
    );
    editor.dispose();

    if (!mounted || updatedName == null || updatedName.trim().isEmpty) return;
    setState(() {
      final controller = _editControllers[index]?['name'];
      if (controller != null) controller.text = updatedName.trim();
    });

    // Stock is deducted by the English/catalogue product name. A name typed in
    // another script will not match the catalogue, so warn (but allow it: it
    // may be a deliberate custom item).
    final typedInIndicScript = RegExp(r'[\u0900-\u0DFF]').hasMatch(updatedName);
    if (typedInIndicScript && _findKnownProduct(updatedName.trim()) == null) {
      _showSnack(
        _voiceBillingLabel(
          'Keep the catalogue name to deduct stock correctly.',
        ),
      );
    }
  }

  Widget _buildItemCard(int idx, ParsedItem item, {required Key key}) {
    _editControllers.putIfAbsent(
      idx,
      () => {
        'name': TextEditingController(text: item.name),
        'qty': TextEditingController(text: item.qty.toString()),
        'price': TextEditingController(text: item.price.toString()),
      },
    );

    final conf = item.confidence;
    final confHigh = conf >= 0.85;
    final confMed = conf >= 0.60 && conf < 0.85;
    final lowConf = conf < 0.60; // 🔧 FIX: Define lowConf variable
    final needsReview = item.quantityPriceAmbiguous || !item.isConfirmed;
    final customProduct =
        !item.catalogMatched &&
        (item.productId == null || item.productId!.isEmpty);
    // < 0.60 = low confidence (red)
    final borderColor = item.quantityPriceAmbiguous
        ? const Color(0xFFF59E0B)
        : confHigh
        ? const Color(0xFF00C853).withValues(
            alpha: 0.7,
          ) // 🟢 Green - exact match
        : confMed
        ? const Color(0xFFFFC107).withValues(
            alpha: 0.7,
          ) // 🟡 Yellow - fuzzy match
        : const Color(
            0xFFFF3D00,
          ).withValues(alpha: 0.7); // 🔴 Red - needs check
    final bgTint = item.quantityPriceAmbiguous
        ? const Color(0xFFFFFBEB)
        : confHigh
        ? const Color(0xFF00C853).withValues(alpha: 0.04)
        : confMed
        ? const Color(0xFFFFC107).withValues(alpha: 0.04)
        : const Color(0xFFFF3D00).withValues(alpha: 0.06);
    final confLabel = confHigh
        ? '✓ ${(conf * 100).toInt()}%'
        : confMed
        ? '~ ${(conf * 100).toInt()}%'
        : '! ${(conf * 100).toInt()}%';
    final confLabelColor = confHigh
        ? const Color(0xFF00C853)
        : confMed
        ? const Color(0xFFFFC107)
        : const Color(0xFFFF3D00);

    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + (idx * 70)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: needsReview
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFE2E8F0),
              width: needsReview ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact header: check toggle + localized product name + status pills + edit/delete
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => setState(
                        () => item.isConfirmed = !item.isConfirmed,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: item.isConfirmed
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF1F5F9),
                          border: Border.all(
                            color: item.isConfirmed
                                ? const Color(0xFF10B981)
                                : const Color(0xFFCBD5E1),
                            width: 1.5,
                          ),
                        ),
                        child: item.isConfirmed
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 15,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Builder(
                            builder: (context) {
                              final edited = _editControllers[idx]!['name']!.text.trim();
                              final canonical = edited.isNotEmpty ? edited : item.name;
                              final localized = (item.displayName != null &&
                                      item.displayName!.trim().isNotEmpty &&
                                      edited == item.name)
                                  ? item.displayName!.trim()
                                  : (VoiceBillingDisplay.productName(
                                          canonical,
                                          _selectedLang.code,
                                        ) ??
                                        canonical);
                              return LiveTranslatedText(
                                localized,
                                locale: _selectedDisplayLocale,
                                style: GoogleFonts.inter(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              );
                            },
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: confHigh
                                  ? const Color(0xFFD1FAE5)
                                  : confMed
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              confLabel,
                              style: GoogleFonts.inter(
                                color: confHigh
                                    ? const Color(0xFF065F46)
                                    : confMed
                                    ? const Color(0xFF92400E)
                                    : const Color(0xFF991B1B),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (customProduct)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: LiveTranslatedText(
                                'Custom • No stock',
                                locale: _selectedDisplayLocale,
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF475569),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (item.quantityPriceAmbiguous)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: LiveTranslatedText(
                                'Qty or price?',
                                locale: _selectedDisplayLocale,
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF92400E),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (item.nameNeedsConfirmation)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFCE7F3),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: LiveTranslatedText(
                                'Name needs review',
                                locale: _selectedDisplayLocale,
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF9D174D),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: Color(0xFF64748B),
                        size: 18,
                      ),
                      onPressed: () => _editDetectedItemName(idx),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFEF4444),
                        size: 19,
                      ),
                      onPressed: () => _removeDetectedItem(idx),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    ),
                  ],
                ),
                if (_selectedDisplayLocale.languageCode != 'en')
                  Padding(
                    padding: const EdgeInsets.only(left: 34, top: 2),
                    child: Text(
                      item.name,
                      style: GoogleFonts.inter(
                        color: const Color(0xFF64748B),
                        fontSize: 11,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                // Quantity and Price fields in a row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QUANTITY',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _editControllers[idx]!['qty'],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFF111827),
                            ),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E7EB),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E7EB),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFF4F46E5),
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PRICE',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _editControllers[idx]!['price'],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFF111827),
                            ),
                            decoration: InputDecoration(
                              prefixText: '₹',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E7EB),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E7EB),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                borderSide: const BorderSide(
                                  color: Color(0xFF4F46E5),
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Live total calculation
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Line Total',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      Builder(
                        builder: (_) {
                          final lineVal = (double.tryParse(_editControllers[idx]!['qty']!.text) ?? 0) *
                              (double.tryParse(_editControllers[idx]!['price']!.text) ?? 0);
                          final formatted = lineVal == lineVal.roundToDouble()
                              ? lineVal.toInt().toString()
                              : lineVal.toStringAsFixed(2);
                          return Text(
                            '₹$formatted',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppSpacing.xs),

                // Warning messages
                if (lowConf)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: const Color(0xFFFF6D00),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _voiceBillingLabel(
                              'Low confidence — please verify',
                            ),
                            style: GoogleFonts.inter(
                              color: const Color(0xFFB45309),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (item.price <= 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.price_check_rounded,
                          color: Color(0xFFF59E0B),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _voiceBillingLabel(
                              'Price not found. Enter it in the bill before saving.',
                            ),
                            style: GoogleFonts.inter(
                              color: const Color(0xFFB45309),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!item.catalogMatched)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFFD97706),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: LiveTranslatedText(
                            _voiceBillingLabel(
                              'Custom item — not in inventory; no stock deduction.',
                            ),
                            locale: _selectedDisplayLocale,
                            style: GoogleFonts.inter(
                              color: const Color(0xFF92400E),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (item.priceWarning != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.report_problem_outlined,
                          color: Color(0xFFEF4444),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OfflineFirstText(
                            item.priceWarning!,
                            kind: DisplayKind.warning,
                            locale: _selectedDisplayLocale,
                            style: GoogleFonts.inter(
                              color: const Color(0xFFB45309),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniField(String hint, TextEditingController ctrl) {
    return SizedBox(
      width: 52,
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: GoogleFonts.rajdhani(
          color: const Color(0xFF82B1FF),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: GoogleFonts.rajdhani(
            color: const Color(0xFF37474F),
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmBar() {
    final total = ParsedItems.where(
      (e) => e.isConfirmed,
    ).fold<double>(0, (s, e) => s + e.qty * e.price);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LiveTranslatedText(
                '${ParsedItems.where((e) => e.isConfirmed).length} ${_voiceBillingLabel('selected')}',
                locale: _selectedDisplayLocale,
                style: GoogleFonts.inter(
                  color: const Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '₹${total == total.roundToDouble() ? total.toInt() : total.toStringAsFixed(2)}',
                style: GoogleFonts.inter(
                  color: const Color(0xFF0F172A),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const Spacer(),
          TextButton(
            onPressed: () => setState(() {
              ParsedItems = [];
              _committedItems = [];
              _lastPreviewItems = [];
              _lastCommittedText = '';
              _transcript = '';
              _lastFinalTranscript = '';
              _transcriptCtrl.clear();
              _clearEditControllers();
            }),
            child: LiveTranslatedText(
              _voiceBillingLabel('Clear'),
              locale: _selectedDisplayLocale,
              style: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(width: AppSpacing.xs),
          ElevatedButton(
            onPressed:
                ParsedItems.any(
                  (item) => item.quantityPriceAmbiguous && !item.isConfirmed,
                )
                ? null
                : _confirmOrder,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            child: LiveTranslatedText(
              _voiceBillingLabel('Add to Bill'),
              locale: _selectedDisplayLocale,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
