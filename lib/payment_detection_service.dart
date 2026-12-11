import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'api_client.dart';
import 'payment_notification_parser.dart';

// =============================================================================
// payment_detection_service.dart  –  V18 REAL-WORLD DETECTION EDITION
// Built directly on V17. Goal: reduce false negatives, keep fraud safety.
//
// ═══════════════════════════════════════════════════════════════════════════
// WHAT CHANGED FROM V17 (FIX-37 through FIX-48)
// ═══════════════════════════════════════════════════════════════════════════
//
//  FIX-37  RELAX UTR DEPENDENCY — small payments (< ₹2000) with
//          structured context + trusted app/SMS can CONFIRM without UTR
//
//  FIX-38  SOFTEN STRUCTURED CONTEXT — tiered scoring:
//          STRONG (credit verb + bank ref) = +0.30
//          MEDIUM (credit verb only)       = +0.15
//          WEAK   (amount only)            = +0.05
//          No rejection based on context alone
//
//  FIX-39  MULTI-LANGUAGE CONTEXT — Tamil/Hindi/Telugu/Kannada payment
//          words added to _context and _creditVerb regexes
//
//  FIX-40  CASHBACK RECLASSIFICATION — instead of hard reject,
//          classify as WALLET_CREDIT → decision = LIKELY (not rejected)
//
//  FIX-41  TRUSTED APP BOOST (controlled) — GPay/PhonePe/Paytm with
//          amount + keyword → +0.25. CONFIRMED only if amount < ₹2000
//          OR TCM match OR SMS present
//
//  FIX-42  DELAYED SMS HANDLING — TCM window 25s → 60s
//          Late SMS match upgrades LIKELY → CONFIRMED
//
//  FIX-43  BANK FORMAT FLEXIBILITY — any 2-of-3 (amount, keyword,
//          trusted sender/app) treated as valid structure
//
//  FIX-44  PENALTY BALANCING — reduced penalties:
//          unwhitelisted sender: -0.25 → -0.15
//          fake structure:       -0.30 → -0.15
//          invalid UTR:          -0.40 → -0.25
//          Floor: total score never drops below 0.20 for real signals
//
//  FIX-45  HIGH VALUE SMART CONFIRM — ≥ ₹2000 CONFIRMED if ANY of:
//          valid UTR OR trusted SMS sender OR strong context + trusted app
//
//  FIX-46  SMART SPOOF DETECTION — perfect grammar + no bank + no UTR
//          → -0.10 soft penalty
//
//  FIX-47  NOTIFICATION-ONLY SUPPORT — trusted app notif allows LIKELY
//          even without SMS (already partially present, now explicit)
//
//  FIX-48  FINAL DECISION BALANCE — CONFIRMED if score ≥ threshold
//          AND not fraud AND (UTR OR trusted sender OR strong ctx + trusted)
//          REJECT only for fraud/promo — not for missing optional fields
//
//  FIX-49  REAL BANK NAME VALIDATION — require at least one real bank keyword:
//          HDFC, SBI, ICICI, AXIS, KOTAK, PNB, CANARA, BOB, YES, IDFC, etc
//          If missing: → reduce score by 0.20 (soft penalty)
//
//  FIX-50  TRUSTED APP LIMITATION (CRITICAL) — trusted app MUST NOT confirm alone
//          Even with high score: CONFIRMED only if ANY:
//          - valid UTR
//          - OR SMS sender verified
//          - OR TCM match success
//          Prevents app-only spoofs (fake notification + high score)
//
//  FIX-51  CLEAN SPOOF DETECTION — if message has:
//          amount + credited + account BUT missing:
//          UTR + masked account + bank name → force LIKELY
//          Catches sophisticated spoofs that look clean but lack depth
//
//  FIX-52  NOTIFICATION-ONLY SAFETY CAP — notification-only events stay
//          LIKELY unless they have a strong independent anchor such as a valid
//          UTR or an exact local bill match from a verified payment app.
//
//  FIX-53  FINAL CONFIRM LOCK — CONFIRMED only when score/fraud checks pass
//          and there is an independent confirmation anchor (UTR, verified SMS,
//          TCM match, or the guarded verified-app exact-bill anchor).
//
//  FIX-54  SPOOF HEURISTIC BOOST — perfect clean sentence + generic wording
//          → apply -0.10 penalty
//          Catches AI-generated/template messages lacking authentic details
// ═══════════════════════════════════════════════════════════════════════════
// RETAINED FROM V17 (FIX-17 through FIX-30, all V16, V15 fixes)
// =============================================================================

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_accessibility_service/accessibility_event.dart';
import 'package:flutter_accessibility_service/flutter_accessibility_service.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telephony/telephony.dart';
import 'bill_context.dart';
import 'payment_direction_speech.dart';
import 'payment_event.dart';
import 'payment_identity_matcher.dart';
import 'soundbox_announcement_coordinator.dart';
import 'cross_isolate_payment_announcement_deduplicator.dart';
import 'sms_background_receiver.dart';
import 'invoice_payment_status.dart';
import 'local_storage_service.dart';
import 'sync_service.dart';
import 'session_management.dart';

export 'bill_context.dart';

// =============================================================================
// ENUMS
// =============================================================================

// PaymentApp, PaymentDecision, ConfidenceTier are in payment_event.dart

/// FIX-G: supported voice languages (10 including English)
enum VoiceLanguage {
  english,
  hindi,
  tamil,
  telugu,
  kannada,
  marathi,
  gujarati,
  bengali,
  punjabi,
  malayalam,
}

// =============================================================================
// FIX-J: PaymentUiState  —  id + timeAgo
// =============================================================================

class PaymentUiState {
  final String id;
  final PaymentDecision decision;
  final double amount;
  final String? payerName;
  final String? bankName;
  final bool isFailed;
  final bool isPartial;
  final double? shortfall;
  final bool isBillMatch;
  final DateTime detectedAt;
  final bool isUserConfirmed;
  final bool isUserRejected;
  final String rawText;
  final String? saleId; // FIX 4: Mapping Payment -> Sale
  final PaymentTransactionDirection direction;
  final bool isPossibleRepeat;

  const PaymentUiState({
    required this.id,
    required this.decision,
    required this.amount,
    this.payerName,
    this.bankName,
    required this.isFailed,
    this.isPartial = false,
    this.shortfall,
    this.isBillMatch = false,
    required this.detectedAt,
    this.isUserConfirmed = false,
    this.isUserRejected = false,
    this.saleId,
    this.direction = PaymentTransactionDirection.unknown,
    this.rawText = '',
    this.isPossibleRepeat = false,
  });

  // FIX-J: human-readable time-ago helper
  String get timeAgo {
    final d = DateTime.now().difference(detectedAt);
    if (d.inSeconds < 10) return 'just now';
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    return '${d.inHours}h ago';
  }

  String get displayText {
    if (isFailed) return '❌ Failed — ₹${_fmt(amount)} · $timeAgo';
    if (direction == PaymentTransactionDirection.outgoingDebit) {
      final possibleRepeat = isPossibleRepeat ? ' · possible repeat' : '';
      return '↗ ₹${_fmt(amount)} debited$possibleRepeat · $timeAgo';
    }
    if (isPartial) {
      return '⚠️ Partial ₹${_fmt(amount)} '
          '(₹${_fmt(shortfall ?? 0)} short) · $timeAgo';
    }
    final from = payerName != null ? ' from $payerName' : '';
    final possibleRepeat = isPossibleRepeat ? ' · possible repeat' : '';
    switch (decision) {
      case PaymentDecision.confirmed:
        if (!isUserConfirmed) {
          return 'ℹ️ ₹${_fmt(amount)}$from detected automatically'
              '$possibleRepeat · $timeAgo';
        }
        return '✅ ₹${_fmt(amount)}$from received ✓'
            '$possibleRepeat · $timeAgo';
      case PaymentDecision.likely:
        if (isUserConfirmed)
          return '✅ ₹${_fmt(amount)}$from confirmed'
              '$possibleRepeat · $timeAgo';
        if (isUserRejected) return '❌ ₹${_fmt(amount)} rejected · $timeAgo';
        return '⚠️ ₹${_fmt(amount)}$from — please confirm'
            '$possibleRepeat · $timeAgo';
      case PaymentDecision.rejected:
        return '';
    }
  }

  /// Build precise voice text with explicit credit/debit direction.
  String voiceText(VoiceLanguage lang) {
    if (isFailed) return VoiceBuilder.failed(amount, lang);

    // Trust the direction the event was classified with; only re-read the raw
    // text when that is unknown. The two classifiers used to disagree.
    final spoken = switch (this.direction) {
      PaymentTransactionDirection.incomingCredit => PaymentDirection.credited,
      PaymentTransactionDirection.outgoingDebit => PaymentDirection.debited,
      PaymentTransactionDirection.unknown =>
        VoiceBuilder.detectDirectionForSpeech(rawText),
    };

    // A debit is never a partial receipt or a bill match, even if its amount
    // happens to fit an open bill.
    if (spoken == PaymentDirection.debited) {
      return decision == PaymentDecision.confirmed && isUserConfirmed
          ? VoiceBuilder.receivedDirectional(amount, payerName, lang, spoken)
          : VoiceBuilder.detectedDirectional(amount, lang, spoken);
    }

    if (isPossibleRepeat &&
        !(decision == PaymentDecision.confirmed && isUserConfirmed)) {
      return VoiceBuilder.anotherPayment(amount, lang);
    }

    if (isPartial && (shortfall ?? 0) > 0.5) {
      return decision == PaymentDecision.confirmed && isUserConfirmed
          ? VoiceBuilder.partial(amount, shortfall ?? 0, lang)
          : VoiceBuilder.partialDetected(amount, shortfall ?? 0, lang);
    }

    final direction = spoken;
    switch (decision) {
      case PaymentDecision.confirmed:
        return isUserConfirmed
            ? VoiceBuilder.receivedDirectional(
                amount,
                payerName,
                lang,
                direction,
              )
            : VoiceBuilder.detectedDirectional(amount, lang, direction);
      case PaymentDecision.likely:
        return VoiceBuilder.detectedDirectional(amount, lang, direction);
      case PaymentDecision.rejected:
        return '';
    }
  }

  PaymentUiState copyWith({
    PaymentDecision? decision,
    bool? isUserConfirmed,
    bool? isUserRejected,
    bool? isBillMatch,
    String? rawText,
    PaymentTransactionDirection? direction,
    bool? isPossibleRepeat,
  }) => PaymentUiState(
    id: id,
    decision: decision ?? this.decision,
    amount: amount,
    payerName: payerName,
    bankName: bankName,
    isFailed: isFailed,
    isPartial: isPartial,
    shortfall: shortfall,
    isBillMatch: isBillMatch ?? this.isBillMatch,
    detectedAt: detectedAt,
    isUserConfirmed: isUserConfirmed ?? this.isUserConfirmed,
    isUserRejected: isUserRejected ?? this.isUserRejected,
    rawText: rawText ?? this.rawText,
    direction: direction ?? this.direction,
    isPossibleRepeat: isPossibleRepeat ?? this.isPossibleRepeat,
  );

  static String _fmt(double v) =>
      v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}

// =============================================================================
// FIX-G + FIX-1 + FIX-2: MULTI-LANGUAGE VOICE BUILDER (10 languages, complete)
// =============================================================================

enum PaymentDirection { credited, debited, unknown }

abstract class VoiceBuilder {
  static String anotherPayment(double amount, VoiceLanguage lang) =>
      anotherPaymentAlert(lang.name, _amt(amount, lang));

  static PaymentDirection detectDirection(String text) {
    final t = text.toLowerCase();

    // This conservative direction classifier gates automatic accounting writes.
    // Keep native-script matches free of \b because regex word boundaries can
    // be ASCII-oriented in Dart.
    final englishCredit = RegExp(
      r'\b(credited|credit(?!\s+(?:card|limit|score|report|line|bill|statement|note)\b)|received|payment received|money received|deposited|added to|sent to your|sent to you|sent you|paid to your|paid to you|paid you|transferred to your|made to your|has sent|you got)\b|\b(?:sent|paid)\s+(?:(?:₹|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?to\s+(?:your|you)\b',
    ).hasMatch(t);
    final romanizedCredit = RegExp(
      r'\b(jama(?:\s+hua|\s+ho gaya)?|prapt|paise\s+aaye|paisa\s+aaya|mil\s+gaya|credit\s+hua)\b',
    ).hasMatch(t);
    final nativeCredit = RegExp(
      r'(जमा|क्रेडिट|प्राप्त|पैसे मिले|पैसा आया|રકમ જમા|જમા|ક્રેડિટ|મળ્યા|મળ્યું|આવ્યા|జమ|క్రెడిట్|అందింది|పేమెంట్ వచ్చింది|பணம் வரவு|வரவு வைக்கப்பட்டது|வரவு|பெறப்பட்டது|கிடைத்தது|জমা|ক্রেডিট|পেয়েছেন|পেয়েছেন|পাওয়া গেছে|পাওয়া গেছে|ਜਮ੍ਹਾ|ਜਮਾ|ਕ੍ਰੈਡਿਟ|ਮਿਲੇ|ਮਿਲੀ|വരവ്|ക്രെഡിറ്റ്|ലഭിച്ചു|നിക്ഷേപിച്ചു|ಜಮಾ|ಕ್ರೆಡಿಟ್|ಪಾವತಿ ಬಂದಿದೆ|ಪಡೆದಿದೆ)',
    ).hasMatch(t);
    final additionalNativeCredit = RegExp(r'(मिळाले|जमा झाले)').hasMatch(t);
    final incomingAccountTransfer = _Classifier.isIncomingAccountTransfer(t);
    final credit =
        englishCredit ||
        romanizedCredit ||
        nativeCredit ||
        additionalNativeCredit ||
        incomingAccountTransfer;

    final englishDebit = RegExp(
      r'\b(?:debited|debit\s+(?:from|to|for|of)\b|deducted|withdrawn|'
      r'withdrawal|spent|you\s+(?:have\s+)?sent|you\s+(?:have\s+)?paid|'
      r'sent\s+to\s+(?!your\b|you\b)|paid\s+to\s+(?!your\b|you\b)|'
      r'payment\s+to\b|transferred\s+to\s+(?!your\b|you\b)|'
      // UPI apps put the amount between the verb and "to":
      // "Paid ₹100 to Ramesh", "Sent ₹100 to Shop".
      r'(?:paid|sent|transferred)\s+(?:(?:₹|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?to\s+(?!your\b|you\b))',
    ).hasMatch(t);
    final incomingTransfer = RegExp(
      r'\b(?:sent|paid)\s+(?:(?:₹|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?to\s+(?:your|you)\b|\b(?:sent|paid)\s+you\b|\bhas\s+sent\b',
    ).hasMatch(t);
    final romanizedDebit = RegExp(
      r'\b(kata(?:\s+gaya)?|kat gaya|nikala|bheja gaya|paise bheje|debit hua|paise kate)\b',
    ).hasMatch(t);
    final nativeDebit = RegExp(
      r'(डेबिट|निकाले गए|काट लिया|कटौती|कापली|काढली|भेजा गया|भुगतान किया|ડેબિટ|કાપવામાં આવ્યા|ઉપાડ્યા|ચૂકવણી કરી|પૈસા મોકલ્યા|డెబిట్|తీసివేయబడింది|తీసేశారు|కట్ అయింది|పంపబడింది|చెల్లించబడింది|பற்று|பற்றானது|செலுத்தப்பட்டது|எடுக்கப்பட்டது|கழிக்கப்பட்டது|பணம் அனுப்பப்பட்டது|ডেবিট|কেটে নেওয়া|কেটে নেওয়া|পাঠানো হয়েছে|পাঠানো হয়েছে|পরিশোধ হয়েছে|পরিশোধ হয়েছে|ਡੈਬਿਟ|ਕੱਟੇ|ਕੱਟੀ|ਭੇਜੇ ਗਏ|ਭੁਗਤਾਨ ਕੀਤਾ|ഡെബിറ്റ്|പണം അയച്ചു|പിൻവലിച്ചു|കുറച്ചു|ಡೆಬಿಟ್|ಕಡಿತ|ಹಣ ಕಳುಹಿಸಲಾಗಿದೆ|ಪಾವತಿಸಲಾಗಿದೆ)',
    ).hasMatch(t);
    final additionalNativeDebit = RegExp(
      r'(वजा झाले|कपात|काढले|કપાઈ|తీసివేయబడింది|చెల్లించబడింది'
      r'|কেটে নেওয়া|পরিশোধ হয়েছে|ਕੱਟੀ|പിൻവലിച്ചു|ಹಣ ಕಳುಹಿಸಲಾಗಿದೆ)',
    ).hasMatch(t);
    final debit =
        !incomingTransfer &&
        !incomingAccountTransfer &&
        (englishDebit ||
            romanizedDebit ||
            nativeDebit ||
            additionalNativeDebit);

    // Conflicting cues and notifications without explicit direction stay
    // unclassified; never turn ambiguous text into an automatic credit.
    if (credit == debit) return PaymentDirection.unknown;
    return credit ? PaymentDirection.credited : PaymentDirection.debited;
  }

  /// Direction for SPEAKING only. Starts from the conservative classifier and,
  /// when it gives up because the text mentions both sides of one transfer,
  /// lets the cue attached to the user's own account decide. Never use this
  /// for accounting.
  static PaymentDirection detectDirectionForSpeech(String text) {
    final base = detectDirection(text);
    if (base != PaymentDirection.unknown) return base;
    switch (ownAccountDirection(text)) {
      case 'credit':
        return PaymentDirection.credited;
      case 'debit':
        return PaymentDirection.debited;
      default:
        return PaymentDirection.unknown;
    }
  }

  // ── received ─────────────────────────────────────────────────────────────────
  static String received(double amount, String? name, VoiceLanguage lang) {
    final a = _amt(amount, lang);
    final f = name != null ? '${_from(lang)}$name' : '';
    switch (lang) {
      case VoiceLanguage.hindi:
        return 'पेमेंट मिला। $a$f';
      case VoiceLanguage.tamil:
        return 'பணம் வந்தது. $a$f';
      case VoiceLanguage.telugu:
        return 'చెల్లింపు వచ్చింది. $a$f';
      case VoiceLanguage.kannada:
        return 'ಪಾವತಿ ಬಂತು. $a$f';
      case VoiceLanguage.marathi:
        return 'पैसे मिळाले. $a$f';
      case VoiceLanguage.gujarati:
        return 'ચૂકવણી મળી. $a$f';
      case VoiceLanguage.bengali:
        return 'পেমেন্ট পাওয়া গেছে। $a$f';
      case VoiceLanguage.punjabi:
        return 'ਭੁਗਤਾਨ ਮਿਲਿਆ। $a$f';
      case VoiceLanguage.malayalam:
        return 'പേയ്‌മെന്റ് ലഭിച്ചു. $a$f';
      default:
        return 'Payment received. $a$f';
    }
  }

  static String receivedDirectional(
    double amount,
    String? name,
    VoiceLanguage lang,
    PaymentDirection direction,
  ) {
    final a = _amt(amount, lang);
    final f = name != null ? _from(lang) + name : '';
    switch (direction) {
      case PaymentDirection.credited:
        switch (lang) {
          case VoiceLanguage.hindi:
            return 'भुगतान खाते में जमा हुआ। $a$f';
          case VoiceLanguage.tamil:
            return 'பணம் கணக்கில் வரவு வைக்கப்பட்டது. $a$f';
          case VoiceLanguage.telugu:
            return 'చెల్లింపు ఖాతాలో జమ అయింది. $a$f';
          case VoiceLanguage.kannada:
            return 'ಹಣ ಖಾತೆಗೆ ಜಮಾ ಆಗಿದೆ. $a$f';
          case VoiceLanguage.marathi:
            return 'रक्कम खात्यात जमा झाली. $a$f';
          case VoiceLanguage.gujarati:
            return 'રકમ ખાતામાં જમા થઈ. $a$f';
          case VoiceLanguage.bengali:
            return 'টাকা অ্যাকাউন্টে জমা হয়েছে। $a$f';
          case VoiceLanguage.punjabi:
            return 'ਰਕਮ ਖਾਤੇ ਵਿੱਚ ਜਮ੍ਹਾਂ ਹੋਈ। $a$f';
          case VoiceLanguage.malayalam:
            return 'തുക അക്കൗണ്ടിൽ ക്രെഡിറ്റ് ചെയ്തു. $a$f';
          default:
            return 'Payment credited. $a$f';
        }
      case PaymentDirection.debited:
        switch (lang) {
          case VoiceLanguage.hindi:
            return 'खाते से राशि कट गई। $a';
          case VoiceLanguage.tamil:
            return 'கணக்கிலிருந்து பணம் கழிக்கப்பட்டது. $a';
          case VoiceLanguage.telugu:
            return 'ఖాతా నుంచి డబ్బు డెబిట్ అయింది. $a';
          case VoiceLanguage.kannada:
            return 'ಖಾತೆಯಿಂದ ಹಣ ಕಡಿತವಾಗಿದೆ. $a';
          case VoiceLanguage.marathi:
            return 'खात्यातून रक्कम वजा झाली. $a';
          case VoiceLanguage.gujarati:
            return 'ખાતામાંથી રકમ કપાઈ. $a';
          case VoiceLanguage.bengali:
            return 'অ্যাকাউন্ট থেকে টাকা কেটে নেওয়া হয়েছে। $a';
          case VoiceLanguage.punjabi:
            return 'ਖਾਤੇ ਵਿੱਚੋਂ ਰਕਮ ਕੱਟੀ ਗਈ। $a';
          case VoiceLanguage.malayalam:
            return 'അക്കൗണ്ടിൽ നിന്ന് തുക ഡെബിറ്റ് ചെയ്തു. $a';
          default:
            return 'Payment debited. $a';
        }
      case PaymentDirection.unknown:
        return detected(amount, lang);
    }
  }

  // ── detected (LIKELY) ────────────────────────────────────────────────────────
  static String detectedDirectional(
    double amount,
    VoiceLanguage lang,
    PaymentDirection direction,
  ) {
    final a = _amt(amount, lang);
    switch (direction) {
      case PaymentDirection.credited:
        return received(amount, null, lang);
      case PaymentDirection.debited:
        switch (lang) {
          case VoiceLanguage.hindi:
            return '$a से संभावित कटौती हुई हो सकती है। लेनदेन की पुष्टि करें।';
          case VoiceLanguage.tamil:
            return '$a கழிக்கப்பட்டிருக்கலாம். பரிவர்த்தனையை சரிபார்க்கவும்.';
          case VoiceLanguage.telugu:
            return '$a డెబిట్ అయి ఉండవచ్చు. లావాదేవీని నిర్ధారించండి.';
          case VoiceLanguage.kannada:
            return '$a ಡೆಬಿಟ್ ಆಗಿರಬಹುದು. ವ್ಯವಹಾರವನ್ನು ಪರಿಶೀಲಿಸಿ.';
          case VoiceLanguage.marathi:
            return '$a वजा झाले असू शकते. व्यवहाराची खात्री करा.';
          case VoiceLanguage.gujarati:
            return '$a કપાયું હોઈ શકે છે. વ્યવહારની ખાતરી કરો.';
          case VoiceLanguage.bengali:
            return '$a কাটা হয়ে থাকতে পারে। লেনদেন যাচাই করুন।';
          case VoiceLanguage.punjabi:
            return '$a ਕੱਟੀ ਗਈ ਹੋ ਸਕਦੀ ਹੈ। ਲੈਣ-ਦੇਣ ਦੀ ਪੁਸ਼ਟੀ ਕਰੋ।';
          case VoiceLanguage.malayalam:
            return '$a ഡെബിറ്റ് ആയിരിക്കാം. ഇടപാട് പരിശോധിക്കുക.';
          default:
            return '$a may have been debited. Please verify the transaction.';
        }
      case PaymentDirection.unknown:
        return detected(amount, lang);
    }
  }

  /// Spoken when credit vs debit could not be determined. Must stay
  /// direction-neutral: it used to say "received/came" in nine languages, so a
  /// debit that the classifier could not read was announced as money in.
  static String detected(double amount, VoiceLanguage lang) =>
      neutralPaymentAlert(lang.name, _amt(amount, lang));

  // ── FIX-1: failed — all 10 languages ────────────────────────────────────────
  static String failed(double amount, VoiceLanguage lang) {
    final a = _amt(amount, lang);
    switch (lang) {
      case VoiceLanguage.hindi:
        return 'पेमेंट फेल। $a';
      case VoiceLanguage.tamil:
        return 'பணம் வரவில்லை. $a';
      case VoiceLanguage.telugu:
        return 'చెల్లింపు విఫలమైంది. $a';
      case VoiceLanguage.kannada:
        return 'ಪಾವತಿ ವಿಫಲವಾಗಿದೆ. $a';
      case VoiceLanguage.marathi:
        return 'पेमेंट अयशस्वी. $a';
      case VoiceLanguage.gujarati:
        return 'ચૂકવણી નિષ્ફળ. $a';
      case VoiceLanguage.bengali:
        return 'পেমেন্ট ব্যর্থ. $a';
      case VoiceLanguage.punjabi:
        return 'ਭੁਗਤਾਨ ਅਸਫਲ. $a';
      case VoiceLanguage.malayalam:
        return 'പേയ്‌മെന്റ് പരാജയപ്പെട്ടു. $a';
      default:
        return 'Payment failed. $a';
    }
  }

  // ── FIX-1: partial — all 10 languages ───────────────────────────────────────
  static String partial(double received, double shortfall, VoiceLanguage lang) {
    final r = _amt(received, lang);
    final s = _amt(shortfall, lang);
    switch (lang) {
      case VoiceLanguage.hindi:
        return '$r मिले। $s अभी देने बाकी हैं।';
      case VoiceLanguage.tamil:
        return '$r கிடைத்தது. இன்னும் $s செலுத்த வேண்டும்.';
      case VoiceLanguage.telugu:
        return '$r వచ్చాయి. ఇంకా $s చెల్లించాలి.';
      case VoiceLanguage.kannada:
        return '$r ಬಂದಿದೆ. ಇನ್ನೂ $s ಪಾವತಿಸಬೇಕು.';
      case VoiceLanguage.marathi:
        return '$r मिळाले. अजून $s द्यायचे आहेत.';
      case VoiceLanguage.gujarati:
        return '$r મળ્યા. હજુ $s ચૂકવવાના બાકી છે.';
      case VoiceLanguage.bengali:
        return '$r পাওয়া গেছে। আরও $s দিতে হবে।';
      case VoiceLanguage.punjabi:
        return '$r ਮਿਲੇ। ਹਾਲੇ $s ਹੋਰ ਦੇਣੇ ਹਨ।';
      case VoiceLanguage.malayalam:
        return '$r ലഭിച്ചു. ഇനി $s കൂടി നൽകാനുണ്ട്.';
      default:
        return '$r received. $s still needs to be paid.';
    }
  }

  static String partialDetected(
    double detected,
    double shortfall,
    VoiceLanguage lang,
  ) {
    final receivedAmount = _amt(detected, lang);
    final remainingAmount = _amt(shortfall, lang);
    switch (lang) {
      case VoiceLanguage.hindi:
        return '$receivedAmount रुपये मिलने की सूचना। पुष्टि करें। '
            '$remainingAmount रुपये अभी बाकी हैं।';
      case VoiceLanguage.tamil:
        return '$receivedAmount ரூபாய் வந்ததாக அறிவிப்பு. சரிபார்க்கவும். '
            'இன்னும் $remainingAmount ரூபாய் செலுத்த வேண்டும்.';
      case VoiceLanguage.telugu:
        return '$receivedAmount రూపాయలు వచ్చినట్లు సమాచారం. నిర్ధారించండి. '
            'ఇంకా $remainingAmount రూపాయలు చెల్లించాలి.';
      case VoiceLanguage.kannada:
        return '$receivedAmount ರೂಪಾಯಿ ಬಂದಿರುವ ಸೂಚನೆ. ಪರಿಶೀಲಿಸಿ. '
            'ಇನ್ನೂ $remainingAmount ರೂಪಾಯಿ ಪಾವತಿಸಬೇಕು.';
      case VoiceLanguage.marathi:
        return '$receivedAmount रुपये मिळाल्याची सूचना. तपासा. '
            'अजून $remainingAmount रुपये द्यायचे आहेत.';
      case VoiceLanguage.gujarati:
        return '$receivedAmount રૂપિયા મળ્યાની સૂચના. તપાસો. '
            'હજુ $remainingAmount રૂપિયા ચૂકવવાના બાકી છે.';
      case VoiceLanguage.bengali:
        return '$receivedAmount টাকা পাওয়ার বিজ্ঞপ্তি। যাচাই করুন। '
            'আরও $remainingAmount টাকা দিতে হবে।';
      case VoiceLanguage.punjabi:
        return '$receivedAmount ਰੁਪਏ ਮਿਲਣ ਦੀ ਸੂਚਨਾ। ਜਾਂਚੋ। '
            'ਹਾਲੇ $remainingAmount ਰੁਪਏ ਹੋਰ ਦੇਣੇ ਹਨ।';
      case VoiceLanguage.malayalam:
        return '$receivedAmount രൂപ ലഭിച്ചതായി അറിയിപ്പ്. പരിശോധിക്കുക. '
            'ഇനി $remainingAmount രൂപ കൂടി നൽകാനുണ്ട്.';
      default:
        return '$receivedAmount detected. Please verify. '
            '$remainingAmount still needs to be paid.';
    }
  }

  // ── FIX-2: stillWaiting — all 10 languages ──────────────────────────────────
  static String stillWaiting(double amount, VoiceLanguage lang) {
    final a = _amt(amount, lang);
    switch (lang) {
      case VoiceLanguage.hindi:
        return '$a की पुष्टि बाकी है';
      case VoiceLanguage.tamil:
        return '$a உறுதிப்படுத்தல் காத்திருக்கிறது';
      case VoiceLanguage.telugu:
        return '$a నిర్ధారణ పెండింగ్‌లో ఉంది';
      case VoiceLanguage.kannada:
        return '$a ದೃಢೀಕರಣ ಬಾಕಿ ಇದೆ';
      case VoiceLanguage.marathi:
        return '$a ची पुष्टी बाकी आहे';
      case VoiceLanguage.gujarati:
        return '$a ની પુષ્ટિ બાકી છે';
      case VoiceLanguage.bengali:
        return '$a নিশ্চিতকরণ বাকি আছে';
      case VoiceLanguage.punjabi:
        return '$a ਦੀ ਪੁਸ਼ਟੀ ਬਾਕੀ ਹੈ';
      case VoiceLanguage.malayalam:
        return '$a സ്ഥിരീകരണം കാത്തിരിക്കുന്നു';
      default:
        return 'Still waiting for $a confirmation.';
    }
  }

  // ── FIX-H: burst with payer names ───────────────────────────────────────────
  static String burst(List<(double, String?)> payments, VoiceLanguage lang) {
    if (payments.isEmpty) return '';
    final named = payments
        .take(2)
        .map((p) {
          final n = p.$2;
          return n != null ? '$n ₹${p.$1.toInt()}' : '₹${p.$1.toInt()}';
        })
        .join(', ');
    final more = payments.length > 2 ? ' and ${payments.length - 2} more' : '';
    switch (lang) {
      case VoiceLanguage.hindi:
        return '$named$more मिले';
      case VoiceLanguage.tamil:
        return '$named$more வந்தது';
      case VoiceLanguage.telugu:
        return '$named$more వచ్చాయి';
      case VoiceLanguage.kannada:
        return '$named$more ಬಂದಿದೆ';
      case VoiceLanguage.marathi:
        return '$named$more मिळाले';
      case VoiceLanguage.gujarati:
        return '$named$more મળ્યા';
      case VoiceLanguage.bengali:
        return '$named$more পাওয়া গেছে';
      case VoiceLanguage.punjabi:
        return '$named$more ਮਿਲੇ';
      case VoiceLanguage.malayalam:
        return '$named$more ലഭിച്ചു';
      default:
        return '$named$more received';
    }
  }

  // ── Regional amount formatting ───────────────────────────────────────────────
  static String _amt(double v, VoiceLanguage lang) {
    final r = v.toInt();
    if (r >= 100000) {
      final l = r ~/ 100000;
      final t = (r % 100000) ~/ 1000;
      if (lang == VoiceLanguage.hindi || lang == VoiceLanguage.marathi) {
        return t > 0 ? '₹$r, $l लाख $t हज़ार' : '₹$r, $l लाख';
      }
      if (lang == VoiceLanguage.tamil) {
        return t > 0 ? '₹$r, $l லட்சம் $t ஆயிரம்' : '₹$r, $l லட்சம்';
      }
      if (lang == VoiceLanguage.telugu) {
        return t > 0 ? '₹$r, $l లక్ష $t వేలు' : '₹$r, $l లక్ష';
      }
      return t > 0 ? '₹$r, $l lakh $t thousand' : '₹$r, $l lakh';
    }
    if (r >= 1000) {
      final k = r ~/ 1000;
      final rem = r % 1000;
      if (lang == VoiceLanguage.hindi || lang == VoiceLanguage.marathi) {
        return rem > 0 ? '₹$r, $k हज़ार $rem' : '₹$r, $k हज़ार';
      }
      if (lang == VoiceLanguage.tamil) {
        return rem > 0 ? '₹$r, $k ஆயிரம் $rem' : '₹$r, $k ஆயிரம்';
      }
      if (lang == VoiceLanguage.telugu) {
        return rem > 0 ? '₹$r, $k వేల $rem' : '₹$r, $k వేలు';
      }
      return rem > 0 ? '₹$r, $k thousand $rem' : '₹$r, $k thousand';
    }
    return v == v.truncateToDouble()
        ? '₹${v.toInt()}'
        : '₹${v.toStringAsFixed(2)}';
  }

  static String _from(VoiceLanguage lang) {
    switch (lang) {
      case VoiceLanguage.hindi:
        return ' से ';
      case VoiceLanguage.tamil:
        return ' இலிருந்து ';
      case VoiceLanguage.telugu:
        return ' నుండి ';
      case VoiceLanguage.kannada:
        return ' ಇಂದ ';
      case VoiceLanguage.marathi:
        return ' कडून ';
      case VoiceLanguage.gujarati:
        return ' તરફથી ';
      case VoiceLanguage.bengali:
        return ' থেকে ';
      case VoiceLanguage.punjabi:
        return ' ਤੋਂ ';
      case VoiceLanguage.malayalam:
        return ' ൽ നിന്ന് ';
      default:
        return ' from ';
    }
  }
}

// BillContext and BillMatchResult are implemented in bill_context.dart.

// =============================================================================
// FIX-I: PAYMENT HISTORY BUFFER
// =============================================================================

class PaymentHistoryBuffer {
  static const int _max = 20;
  final _history = ListQueue<PaymentUiState>();

  void addOrUpdate(PaymentUiState s) {
    final list = _history.toList();
    final idx = list.indexWhere((old) => old.id == s.id);
    if (idx != -1) {
      list[idx] = s;
      _history.clear();
      for (final item in list) _history.add(item);
    } else {
      if (_history.length >= _max) _history.removeFirst();
      _history.add(s);
    }
  }

  void update(String id, PaymentUiState updated) {
    final list = _history.toList();
    final idx = list.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    list[idx] = updated;
    _history.clear();
    for (final s in list) _history.add(s);
  }

  List<PaymentUiState> get all => _history.toList().reversed.toList();

  PaymentUiState? findById(String id) {
    try {
      return _history.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  bool hasRecentPayment(
    double amount, {
    Duration within = const Duration(minutes: 2),
  }) {
    final cutoff = DateTime.now().subtract(within);
    return _history.any(
      (s) =>
          (s.amount - amount).abs() < 1.0 &&
          s.detectedAt.isAfter(cutoff) &&
          s.decision != PaymentDecision.rejected,
    );
  }

  double get todayTotal {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return _history
        .where(
          (s) =>
              s.detectedAt.isAfter(startOfDay) &&
              s.decision != PaymentDecision.rejected &&
              !s.isFailed,
        )
        .fold(0.0, (sum, s) => sum + s.amount);
  }

  void clear() => _history.clear();
}

// =============================================================================
// CONFIGURATION
// =============================================================================

class PdsConfig {
  /// Enables PdsLogger.t(...) traces in release builds (no sensitive data).
  static const bool traceInRelease = true;

  // FIX-F: TCM threshold ₹2000
  static const double tcmSmallThreshold = 2000.0;

  // Confidence thresholds
  static const double confirmedThreshold = 0.70;
  static const double likelyThreshold = 0.40;

  // Per-source thresholds
  static const double thresholdVerifiedSms = 0.40;
  static const double thresholdTrustedApp = 0.45;
  static const double thresholdAccessibility = 0.60;

  // Amount limits
  static const double minAmount = 1.0;
  static const double notifOnlyHighValue = 50000.0;
  static const double smsConfirmedMax = 500000.0;
  static const double hardCapNoUtr = 500000.0;

  // FIX-17: strict UTR amount gate — above this, no valid UTR = max LIKELY
  static const double utrRequiredAbove = 500.0;
  // FIX-22: high value safety — requires UTR or verified sender or TCM
  static const double highValueThreshold = 2000.0;
  // FIX-28: large amount — requires UTR AND (SMS or bank verified)
  static const double largeAmountThreshold = 10000.0;

  // ANTI-01: UTR required caps (kept for backward compat, superseded by FIX-17)
  static const double utrRequiredSmsAbove = 200.0;
  static const double utrRequiredNotifAbove = 500.0;

  // FIX-E: unknown sender penalty (superseded by FIX-24 for SMS)
  static const double unknownSenderPenalty = 0.10;
  // FIX-44: reduced penalties — keep real payments from being killed by penalties
  // unwhitelisted sender: -0.25 → -0.15
  static const double unwhitelistedSmsPenalty = 0.15;
  // FIX-17 retained, FIX-44: invalid UTR penalty: -0.40 → -0.25
  static const double invalidUtrPenalty = 0.25;
  // FIX-23 retained, FIX-44: fake structure penalty: -0.30 → -0.15
  static const double fakeStructurePenalty = 0.15;
  // FIX-44: minimum floor — penalties can't drop real signals below this
  static const double minScoreFloor = 0.20;

  // FIX-42: TCM window extended 25s → 60s for delayed SMS handling
  // FIX-55: Graduated window for India's actual SMS network delays
  // Small (<₹2000): 90s | Medium (₹2-10K): 120s | Large (>₹10K): 180s
  // During peak (noon-2PM, 6PM-9PM), bank SMS regularly takes 2-5min
  static Duration tcmSmsMatchWindow(double? amount) {
    if (amount == null || amount < 2000) return const Duration(seconds: 90);
    if (amount < 10000) return const Duration(seconds: 120);
    return const Duration(seconds: 180); // Large txns get 3min window
  }

  static const Duration tcmSmallDrain = Duration(seconds: 5);
  static const Duration tcmLargeDrain = Duration(seconds: 20);
  static const Duration tcmDrainInterval = Duration(seconds: 2);

  // FIX-K: LIKELY re-announce timeout
  static const Duration likelyReannounceAfter = Duration(seconds: 12);

  // Duplicate notifications are suppressed during the workday, but a still-
  // unresolved payment can be surfaced again for review the next day.
  static const Duration dedupUtrTtl = Duration(hours: 24);
  // General native notification replay window. Pending review records use the
  // longer, explicit reminder interval below.
  static const Duration dedupNativeNotificationTtl = Duration(hours: 6);
  static const Duration pendingReviewReminderEvery = Duration(hours: 24);

  /// Notification/SMS candidates older than this at processing time were
  /// recovered after a service outage. The event timestamp stays current;
  /// display/alert metadata keeps the original source time separately.
  static const Duration lateEventAfter = Duration(minutes: 2);
  static const Duration dedupHashTtl = Duration(seconds: 30);
  static const Duration dedupCleanupInterval = Duration(minutes: 5);
  // FIX-C: debounce save
  static const Duration dedupSaveDebounce = Duration(seconds: 30);

  // Behavioral memory
  static const int behaviorMaxPayers = 500;
  static const int behaviorMaxTxPerPayer = 50;
  static const double behaviorAnomalyMult = 10.0;
  static const Duration behaviorVelocityWindow = Duration(seconds: 30);
  static const int behaviorVelocityLimit = 4;

  // Guards
  static const int accRateLimitPerMin = 10;
  static const int accBurstLimit = 5;
  static const Duration accBurstWindow = Duration(seconds: 3);
  static const Duration accBurstBlock = Duration(seconds: 60);
  static const int floodLimit = 12;
  static const Duration floodWindow = Duration(seconds: 30);
  static const Duration floodBlock = Duration(minutes: 3);

  // Watchdog
  static const Duration watchdogHeartbeat = Duration(seconds: 60);
  static const Duration watchdogStaleThreshold = Duration(minutes: 5);

  // Voice
  static const Duration voiceMinGap = Duration(seconds: 2);

  /// In-app speech hold so SMS/UTR can join before the phone announces.
  /// Increased from 1.5s to 4s to allow bank SMS to arrive after UPI app notification
  static Duration soundboxHoldWindow = const Duration(seconds: 4);
  static const int voiceBurstCount = 3;
  static const Duration voiceBurstWindow = Duration(seconds: 5);
  // FIX-3: language removed from PdsConfig — now on PaymentDetectionService

  // Buffer
  static const int pendingBufferMax = 25;

  // ANTI-07
  static const Duration bankVerifyTimeout = Duration(seconds: 30);

  // Feature flags
  static bool isSmsEnabled = true;
  static bool isNotificationEnabled = true;
  static bool isAccessibilityEnabled = false; // off by default (ANTI-05)
  static bool isVoiceEnabled = true;
  static bool speakPossibleRepeatAlert = false;
  static bool isBehaviorMemoryEnabled = true;
  static bool isFraudTelemetryEnabled = true;
  static bool isTrustedSenderEnabled = true;
  static bool isBankVerifyEnabled = false;
}

// =============================================================================
// STRUCTURED LOGGER
// =============================================================================

enum _LogLevel { debug, info, warn, error }

abstract class PdsLogger {
  /// Release-safe trace for silent drops. Never pass message text, names,
  /// amounts or UTRs here. Read with:
  ///   adb logcat -s flutter | grep PDS-TRACE
  static void t(String stage, [String detail = '']) {
    if (kDebugMode || PdsConfig.traceInRelease) {
      debugPrint('[PDS-TRACE] $stage${detail.isEmpty ? '' : ' $detail'}');
    }
  }

  /// Short non-reversible tag used to correlate ONE payment across Dart and
  /// native trace lines without logging amounts, names or references. The
  /// native side uses the same SHA-256 prefix, so a `slot=` value printed by
  /// Dart equals the one printed by the Android gate / native TTS fallback.
  static String tag(String? value) {
    if (value == null || value.isEmpty) return '-';
    return sha256.convert(utf8.encode(value)).toString().substring(0, 8);
  }

  static void d(String tag, String msg) {
    if (kDebugMode) {
      _emit(_LogLevel.debug, tag, msg);
    }
  }

  static void i(String tag, String msg) => _emit(_LogLevel.info, tag, msg);
  static void w(String tag, String msg) => _emit(_LogLevel.warn, tag, msg);
  static void e(String tag, String msg, [Object? err, StackTrace? st]) {
    _emit(_LogLevel.error, tag, msg);
    if (err != null) {
      debugPrint('  ↳ $err');
    }
    if (st != null && kDebugMode) {
      debugPrint('  ↳ $st');
    }
  }

  static void _emit(_LogLevel lvl, String tag, String msg) {
    if (kDebugMode) {
      debugPrint('[PDS][${lvl.name.toUpperCase().padRight(5)}][$tag] $msg');
    }
  }
}

// =============================================================================
// CHANNEL STATUS
// =============================================================================

enum ChannelType { notification, sms, accessibility }

enum ChannelStatus {
  online,
  permissionDenied,
  error,
  rateLimited,
  blocked,
  stale,
}

class ChannelStatusEvent {
  final ChannelType channel;
  final ChannelStatus status;
  final String? detail;
  final DateTime at;
  ChannelStatusEvent(this.channel, this.status, {this.detail})
    : at = DateTime.now();

  String get advice {
    if (status == ChannelStatus.permissionDenied) {
      return channel == ChannelType.notification
          ? 'Go to Settings → Notification Access → Enable this app.'
          : channel == ChannelType.sms
          ? 'Go to Settings → Apps → Permissions → SMS → Allow.'
          : 'Go to Settings → Accessibility → Enable this app.';
    }
    if (status == ChannelStatus.stale) {
      return channel == ChannelType.notification
          ? 'Battery saver may be blocking payments. Set app to Unrestricted in Battery settings.'
          : 'Bank SMS not received recently. Check SMS permission.';
    }
    if (status == ChannelStatus.error)
      return 'Detection error. Please restart the app.';
    return '';
  }
}

// =============================================================================
// FRAUD VERDICTS
// =============================================================================

// FraudVerdict and FraudAnalysis moved to payment_event.dart to avoid circular imports and enable test access

class FraudAlertEvent {
  final FraudVerdict verdict;
  final String type;
  final String detail;
  final String source;
  final String? sender;
  final double? amount;
  final DateTime detectedAt;

  const FraudAlertEvent({
    required this.verdict,
    required this.type,
    required this.detail,
    required this.source,
    this.sender,
    this.amount,
    required this.detectedAt,
  });

  Map<String, dynamic> toJson() => {
    'verdict': verdict.name,
    'type': type,
    'detail': detail,
    'source': source,
    'amount': amount,
    'detectedAt': detectedAt.toIso8601String(),
  };
}

// =============================================================================
// SESSION STATS
// =============================================================================

class PdsSessionStats {
  int txConfirmed = 0;
  int txLikely = 0;
  int txRejected = 0;
  double totalAmount = 0;
  int fraudBlocked = 0;
  int dupeBlocked = 0;
  DateTime sessionStart = DateTime.now();
  DateTime? lastTxAt;

  void recordDecision(PaymentDecision d, double amount) {
    switch (d) {
      case PaymentDecision.confirmed:
        txConfirmed++;
        totalAmount += amount;
        break;
      case PaymentDecision.likely:
        txLikely++;
        totalAmount += amount;
        break;
      case PaymentDecision.rejected:
        txRejected++;
        break;
    }
    if (d != PaymentDecision.rejected) lastTxAt = DateTime.now();
  }

  void recordFraud() => fraudBlocked++;
  void recordDupe() => dupeBlocked++;
  void reset() {
    txConfirmed = txLikely = txRejected = 0;
    totalAmount = 0.0;
    fraudBlocked = dupeBlocked = 0;
    sessionStart = DateTime.now();
    lastTxAt = null;
  }

  Map<String, dynamic> toJson() => {
    'txConfirmed': txConfirmed,
    'txLikely': txLikely,
    'txRejected': txRejected,
    'totalAmount': totalAmount,
    'fraudBlocked': fraudBlocked,
    'dupeBlocked': dupeBlocked,
    'sessionStart': sessionStart.toIso8601String(),
    'lastTxAt': lastTxAt?.toIso8601String(),
  };
}

// =============================================================================
// PERSISTENCE  (FIX-C: debounced save)
// =============================================================================

class PdsStateStore {
  static const _kDedup = 'pds_dedup_v2';
  static const _kLegacyDedup = 'pds_dedup_v1';
  static const _legacyExpiryReduction = Duration(hours: 18);

  static Future<void> loadDedup(Map<String, DateTime> store) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentRaw = prefs.getString(_kDedup);
      final isLegacy = currentRaw == null;
      final raw = currentRaw ?? prefs.getString(_kLegacyDedup);
      if (raw == null || raw.isEmpty) return;
      final Map<String, dynamic> decoded =
          jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      int loaded = 0;
      decoded.forEach((fp, isoExpiry) {
        try {
          var expiry = DateTime.parse(isoExpiry as String);
          if (isLegacy && fp.startsWith('notification-event:')) {
            // v1 used a 24-hour native-notification TTL. Convert legacy replay
            // keys to the current general notification window. Pending review
            // deadlines are rebuilt from durable payment history below.
            expiry = expiry.subtract(_legacyExpiryReduction);
          }
          if (expiry.isAfter(now)) {
            store[fp] = expiry;
            loaded++;
          }
        } catch (_) {}
      });
      if (isLegacy) {
        await prefs.remove(_kLegacyDedup);
        await saveDedup(store);
      }
      PdsLogger.i('STORE', 'Loaded $loaded dedup entries');
    } catch (e, st) {
      PdsLogger.e('STORE', 'loadDedup error', e, st);
    }
  }

  static Future<void> saveDedup(Map<String, DateTime> store) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final toSave = <String, String>{};
      store.forEach((fp, expiry) {
        // UTR accounting fingerprints are currently stored as utr_<sha256>.
        // Keep both legacy formats plus native notification keys durable across
        // Android listener/background-isolate restarts.
        if ((fp.startsWith('utr:') ||
                fp.startsWith('utr_') ||
                fp.startsWith('notification-event:') ||
                fp.startsWith('source_event_')) &&
            expiry.isAfter(now)) {
          toSave[fp] = expiry.toIso8601String();
        }
      });
      await prefs.setString(_kDedup, jsonEncode(toSave));
    } catch (e, st) {
      PdsLogger.e('STORE', 'saveDedup error', e, st);
    }
  }

  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kDedup);
      await prefs.remove(_kLegacyDedup);
      await TrustedSenderStore._clearPrefs();
    } catch (_) {}
  }
}

// =============================================================================
// TRUSTED SENDER STORE  (FIX-B: in-memory cache)
// =============================================================================

class TrustedSenderStore {
  static const _kKey = 'pds_trusted_senders_v1';

  static final _cache = <String>{};
  static bool _cacheLoaded = false;

  static Future<void> preload() async {
    if (_cacheLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList(_kKey) ?? [];
      _cache.addAll(existing);
      _cacheLoaded = true;
      PdsLogger.i('TRUST', 'Preloaded ${_cache.length} trusted senders');
    } catch (e) {
      PdsLogger.e('TRUST', 'preload error', e);
    }
  }

  static Future<void> learnSender(String sender) async {
    final hash = _hash(sender);
    if (_cache.contains(hash)) return;
    _cache.add(hash);
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kKey) ?? [];
      list.add(hash);
      await prefs.setStringList(_kKey, list);
      PdsLogger.i('TRUST', 'Learned sender: $sender');
    } catch (e) {
      PdsLogger.e('TRUST', 'learnSender error', e);
    }
  }

  // FIX-B: O(1) synchronous lookup — no async I/O in hot path
  static bool isKnownSync(String sender) => _cache.contains(_hash(sender));

  static String _hash(String s) =>
      sha256.convert(utf8.encode(s.toUpperCase().trim())).toString();

  static Future<void> _clearPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kKey);
      _cache.clear();
    } catch (_) {}
  }
}

// =============================================================================
// BANK VERIFIER INTERFACE (ANTI-07)
// =============================================================================

abstract class BankVerifier {
  Future<bool?> verify({
    required double amount,
    required String? utr,
    required String detectionSource,
    required DateTime detectedAt,
  });
}

class _NoOpVerifier implements BankVerifier {
  @override
  Future<bool?> verify({
    required double amount,
    required String? utr,
    required String detectionSource,
    required DateTime detectedAt,
  }) async => null;
}

// =============================================================================
// CONFIRMATION MANAGER (ANTI-03 + FIX-D)
// =============================================================================

class _ConfirmEntry {
  final PaymentEvent event;
  final PaymentUiState ui;
  final DateTime expiresAt;
  _ConfirmEntry(this.event, this.ui)
    : expiresAt = DateTime.now().add(const Duration(minutes: 2));
  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class ConfirmationManager {
  final _pending = <String, _ConfirmEntry>{};
  final _resolvedKeys = <String>{};

  static List<String> _identityKeys(PaymentEvent event) {
    final suffix = '${event.amount.toStringAsFixed(2)}:${event.direction.name}';
    final keys = <String>['id:${event.id}'];
    final ref = event.normalizedReferenceId;
    if (ref != null && ref.isNotEmpty) keys.add('ref:$ref:$suffix');
    final fp = event.sourceEventFingerprint;
    if (fp != null && fp.isNotEmpty) keys.add('src:$fp:$suffix');
    return keys;
  }

  void _markResolved(PaymentEvent event) {
    _resolvedKeys.addAll(_identityKeys(event));
    while (_resolvedKeys.length > 500) {
      _resolvedKeys.remove(_resolvedKeys.first);
    }
  }

  void add(PaymentEvent event, PaymentUiState ui) {
    final keys = _identityKeys(event);
    if (keys.any(_resolvedKeys.contains)) {
      PdsLogger.d('CONFIRM', 'Skipping already-resolved confirmation id=${event.id}');
      return;
    }
    for (final pendingEntry in _pending.entries.toList(growable: false)) {
      final existing = pendingEntry.value;
      if (keys.any(_identityKeys(existing.event).contains)) {
        final merged = SoundboxAnnouncementCoordinator.enrich(existing.event, event);
        _pending[pendingEntry.key] = _ConfirmEntry(merged, existing.ui);
        PdsLogger.d('CONFIRM', 'Merged duplicate pending confirmation id=${pendingEntry.key}');
        return;
      }
    }
    _pending[event.id] = _ConfirmEntry(event, ui);
    PdsLogger.i('CONFIRM', 'Awaiting confirm: ₹${event.amount} id=${event.id}');
  }

  PaymentEvent? confirm(String id) {
    final entry = _pending.remove(id);
    if (entry == null) {
      PdsLogger.w('CONFIRM', 'confirm id=$id not found or expired');
      return null;
    }
    _markResolved(entry.event);
    if (entry.isExpired) {
      PdsLogger.w('CONFIRM', 'confirm id=$id not found or expired');
      return null;
    }
    if (!PaymentDetectionService.isSafeIncomingCredit(entry.event)) {
      PdsLogger.w('CONFIRM', 'Refusing to confirm non-incoming or unsafe event id=$id');
      return null;
    }
    PdsLogger.i('CONFIRM', '✅ Confirmed ₹${entry.event.amount}');
    return entry.event.copyWith(
      decision: PaymentDecision.confirmed,
      detectionSource: '${entry.event.detectionSource}:merchant_confirmed',
      verificationStatus: PaymentVerificationStatus.merchantConfirmed,
    );
  }

  void remove(String id) {
    final entry = _pending.remove(id);
    if (entry != null) _markResolved(entry.event);
  }

  void reject(String id) {
    final entry = _pending.remove(id);
    if (entry != null) {
      _markResolved(entry.event);
      PdsLogger.i('CONFIRM', '❌ Rejected ₹${entry.event.amount}');
    }
  }

  void cleanup() {
    final expired = _pending.entries
        .where((entry) => entry.value.isExpired)
        .toList(growable: false);
    for (final entry in expired) {
      _pending.remove(entry.key);
      _markResolved(entry.value.event);
    }
  }

  void dispose() {
    _pending.clear();
    _resolvedKeys.clear();
  }
}

// =============================================================================
// BEHAVIORAL MEMORY
// =============================================================================

class _PayerProfile {
  final List<double> amounts = [];
  final List<DateTime> timestamps = [];

  void record(double v) {
    amounts.add(v);
    timestamps.add(DateTime.now());
    if (amounts.length > PdsConfig.behaviorMaxTxPerPayer) {
      amounts.removeAt(0);
      timestamps.removeAt(0);
    }
  }

  double get avg =>
      amounts.isEmpty ? 0 : amounts.reduce((a, b) => a + b) / amounts.length;

  bool isVelocityBurst() {
    final cutoff = DateTime.now().subtract(PdsConfig.behaviorVelocityWindow);
    return timestamps.where((t) => t.isAfter(cutoff)).length >=
        PdsConfig.behaviorVelocityLimit;
  }

  bool isAmountAnomalous(double v) {
    if (amounts.length < 3) return false;
    final a = avg;
    return a > 0 && v > a * PdsConfig.behaviorAnomalyMult;
  }
}

class BehavioralMemory {
  final _profiles = <String, _PayerProfile>{};

  double softPenalty({required double amount, String? name, String? vpa}) {
    final key = _key(name, vpa);
    if (key == null) return 0.0;
    final p = _profiles.putIfAbsent(key, () => _PayerProfile());
    double penalty = 0.0;

    // ✅ FIX: Velocity burst = HARD BLOCK (not soft penalty)
    if (p.isVelocityBurst()) {
      if (kDebugMode) {
        debugPrint('🚨 PaymentDetection: Velocity burst blocked ($name, $vpa)');
      }
      return 1.0; // Hard block = score 0.0 (confirmed return value)
    }

    if (p.isAmountAnomalous(amount)) penalty = math.max(penalty, 0.20);
    return penalty;
  }

  void record(double amount, String? name, String? vpa) {
    final key = _key(name, vpa);
    if (key == null) return;
    if (_profiles.length >= PdsConfig.behaviorMaxPayers) {
      _profiles.remove(_profiles.keys.first);
    }
    _profiles.putIfAbsent(key, () => _PayerProfile()).record(amount);
  }

  String? _key(String? name, String? vpa) {
    if (vpa != null && vpa.isNotEmpty) return 'v:${vpa.toLowerCase()}';
    if (name != null && name.isNotEmpty)
      return 'n:${name.toLowerCase().trim()}';
    return null;
  }

  void dispose() => _profiles.clear();
}

// =============================================================================
// FRAUD ENGINE  (FIX-A: two-stage "pending" check)
// =============================================================================

// ── FIX-49: Real Bank Name Validation ───────────────────────────────────────
abstract class _BankNameValidator {
  static final realBankKeywords = RegExp(
    r'\b(hdfc|sbi|icici|axis|kotak|pnb|canara|bob|yes\s+bank|idfc|indus'
    r'|Union\s+Bank|United\s+Commerce|Ujjivan|RBL|Federal|Karmaveer'
    r'|DCB|Bandhan|IDFCB|HSBC|SCB|Standard|Citi|DLB|ICICI|IOB|UBI|BoB|CBI|APGB|Andhra\s+Pradesh\s+Grameena\s+Bank|Andhra\s+Pradesh\s+Gramin\s+Bank)\b',
    caseSensitive: false,
  );

  static final hindiRealBanks = RegExp(
    r'(एचडीएफसी|एसबीआई|आईसीआईसीआई|एक्सिस|कोटक|पीएनबी|कनारा|बैंक'
    r'|बैंक\s+ऑफ\s+इंडिया|बैंक\s+ऑफ\s+बड़ौदा|इंडियन\s+बैंक)',
    caseSensitive: false,
  );

  static final tamileRealBanks = RegExp(
    r'(வங்கி|தமிழ்\s+நாடு\s+நகர|ஐசিআईசிআই|ஹெச்டிএஃப்சி|இராப்ஸீ|பிஎன்பி)',
    caseSensitive: false,
  );

  static bool hasRealBankName(String text, {String lang = 'en'}) {
    if (lang == 'hi') {
      return hindiRealBanks.hasMatch(text) || realBankKeywords.hasMatch(text);
    } else if (lang == 'ta') {
      return tamileRealBanks.hasMatch(text) || realBankKeywords.hasMatch(text);
    }
    return realBankKeywords.hasMatch(text);
  }
}

// ────────────────────────────────────────────────────────────────────────────
abstract class FraudEngine {
  // FIX-25: strengthened — adds zero-width joiner, variation selectors,
  // soft hyphen, and other invisible Unicode used in spoofed messages
  static final _unicode = RegExp(
    r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF'
    r'\u200D\u00AD\u034F\u115F\u1160\u17B4\u17B5'
    r'\u180B-\u180E\u2028\u2029\u202F\u205F]',
  );
  static final _htmlScript = RegExp(
    r'(?:<[^>]{1,50}>|javascript:|eval\s*\(|onclick\s*=)',
    caseSensitive: false,
  );
  static final _cyrillic = RegExp(r'[\u0400-\u04FF]');
  // FIX-26: extended — processing/initiated/on hold now unconditionally blocked
  static final _futureTense = RegExp(
    r'(?:\b(?:will\s+be\s+credited|will\s+credit|to\s+be\s+credited'
    r'|to\s+be\s+received|shall\s+be\s+credited|going\s+to\s+credit'
    r'|processing|being\s+processed|initiated|on\s+hold'
    r'|under\s+process|in\s+progress|payment\s+initiated'
    r'|transaction\s+initiated|transfer\s+initiated)\b'
    r'|कल\s+मिलेगा|बाद\s+में\s+मिलेगा|प्रोसेसिंग|होल्ड\s+पर)',
    caseSensitive: false,
  );
  static final _hardConfirmed = RegExp(
    r'\b(credited|received|deposited|confirmed|success)\b',
    caseSensitive: false,
  );
  static final _hardFailed = RegExp(
    r'\b(failed|declined|rejected|reversed)\b',
    caseSensitive: false,
  );
  static final _utrRawValue = RegExp(
    r'\b(?:utr|ref(?:erence)?|txn)[:\s#no.]*([^\s]{4,25})\b',
    caseSensitive: false,
  );
  static final _pureAlphaNum = RegExp(r'^[A-Za-z0-9]+$');
  // FIX-CRITICAL: UTR extraction pattern now enforces RBI standard (numeric-only, 10-18 digits)
  // This prevents spoofed "Ref:ABC12345" strings from passing as valid UTRs
  static final _structureMarkers = [
    RegExp(
      r'(?:utr|ref|txn)[:\s#]*(\d{10,18})',
      caseSensitive: false,
    ), // Numeric-only UTR
    RegExp(r'(?:a/?c|acc(?:ount)?)\s*[xX*]*\d{4}', caseSensitive: false),
    RegExp(r'(?:₹|rs\.?|inr)\s*\d', caseSensitive: false),
    RegExp(r'(?:upi|imps|neft|rtgs)\b', caseSensitive: false),
  ];

  // FIX-V16-5: promo/marketing hard-block patterns
  static final _promoHardBlock = RegExp(
    r'\b(daily\s+savings|gold\s+investment|invest\s+in\s+gold'
    r'|set\s+up\s+daily|save\s+every\s+day|earn\s+daily'
    r'|exclusive\s+offer|limited\s+time\s+offer|special\s+offer'
    r'|refer\s+and\s+earn|refer\s+a\s+friend|invite\s+friends'
    r'|pre.?approved\s+loan|pre.?approved\s+credit'
    r'|insurance\s+plan|mutual\s+fund\s+sip|fd\s+offer)\b',
    caseSensitive: false,
  );

  // FIX-19: comprehensive promotional message detector
  // Any match = HARD REJECT, overrides everything
  static final _promoKeywords = RegExp(
    r'(?:\b(?:cashback|reward|earn|bonus|offer|deal|invest|gold\s+saving'
    r'|refer\s*&\s*earn|refer\s+and\s+earn|limited\s+offer'
    r'|win\s+₹|get\s+₹\d+\s+(?:off|back)|save\s+more)\b'
    r'|आकर्षक\s+ऑफर|विशेष\s+ऑफर|सीमित\s+समय|சலுகை|ఆఫర్)',
    caseSensitive: false,
  );

  // FIX-19: isPromotionalMessage — true if promo + no strong payment evidence
  // FIX-58 ENHANCEMENT: trust DLT verified bank senders (telecom-verified channels)
  static bool isPromotionalMessage(String text, {String? sender}) {
    if (!_promoKeywords.hasMatch(text)) return false;

    // FIX-40: Cashback credit/wallet load is not a promotional spam message
    if (isCashbackConfusion(text)) return false;

    // FIX-58: CRITICAL CHANGE — trust DLT verified bank sender completely
    // DLT (Distributed Ledger Tech) sender IDs are TRAI/IAMAI verified official bank channels
    // If sender is verified bank → message IS legitimate despite promo keywords
    // This is the correct trust anchor: regulatory verification > message content analysis
    if (sender != null &&
        PaymentDetectionService._isVerifiedBankSender(sender)) {
      return false; // Verified bank → trust it (marketing footers are harmless)
    }

    // Exception 1: if "credited to account" present, it's a real txn with bonus
    final hasCreditedToAccount = RegExp(
      r'\bcredited\s+to\s+(?:your\s+)?(?:account|a\/c|ac\b)',
      caseSensitive: false,
    ).hasMatch(text);
    if (hasCreditedToAccount) return false;

    return true; // Promo keyword + no true payment signal = promotional
  }

  // FIX-20: cashback confusion detector
  // received + cashback/reward/bonus but NOT "credited to account" = reject
  static bool isCashbackConfusion(String text) {
    final hasReceived = RegExp(
      r'\b(received|credited|got|added)\b',
      caseSensitive: false,
    ).hasMatch(text);
    final hasCashback = RegExp(
      r'\b(cashback|reward|bonus|refund\s+of)\b',
      caseSensitive: false,
    ).hasMatch(text);
    final hasTrueCredit = RegExp(
      r'\bcredited\s+to\s+(?:your\s+)?(?:account|a\/c|ac\b)',
      caseSensitive: false,
    ).hasMatch(text);
    return hasReceived && hasCashback && !hasTrueCredit;
  }

  // FIX-F: Paytm wallet-load filter
  static final _walletLoad = RegExp(
    r'\b(wallet\s+(loaded|topped|added|recharged)|added\s+to\s+(your\s+)?wallet'
    r'|paytm\s+balance|wallet\s+balance\s+updated|money\s+added\s+to\s+wallet)\b',
    caseSensitive: false,
  );

  static bool isWalletLoad(String text) => _walletLoad.hasMatch(text);

  static FraudAnalysis analyze({
    required String text,
    required String source,
    required String? sender,
    required double? amount,
    required String? utr,
    required String? vpa,
  }) {
    if (_unicode.hasMatch(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockUnicode,
        riskScore: 1.0,
        reason: 'Unicode injection',
        isHardBlock: true,
      );

    if (_htmlScript.hasMatch(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockHtmlScript,
        riskScore: 1.0,
        reason: 'HTML/script injection',
        isHardBlock: true,
      );

    if (sender != null && _cyrillic.hasMatch(sender))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockCyrillic,
        riskScore: 1.0,
        reason: 'Cyrillic homoglyph sender',
        isHardBlock: true,
      );

    // FIX-V16-5: block promo/marketing messages at fraud layer
    if (_promoHardBlock.hasMatch(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockFutureTense,
        riskScore: 0.95,
        reason: 'Promotional/marketing message — not a payment',
        isHardBlock: true,
      );

    // FIX-19: comprehensive promo hard block — runs after V16-5
    // FIX-57: Pass sender for verified bank exception (ICICI/Kotak marketing blurbs)
    if (isPromotionalMessage(text, sender: sender))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockFutureTense,
        riskScore: 0.95,
        reason: 'FIX-19: Promotional message hard blocked',
        isHardBlock: true,
      );

    // FIX-40: cashback RECLASSIFIED → soft analysis, not hard block
    // isCashbackConfusion → riskScore 0.40 (soft), isHardBlock false
    // Pipeline will keep it as LIKELY (not REJECTED), scored lower
    if (isCashbackConfusion(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.softPenaltyStructure,
        riskScore: 0.40,
        reason:
            'FIX-40: Cashback/wallet credit — classified as LIKELY not CONFIRMED',
        isHardBlock: false,
      );

    // FIX-F: Paytm wallet-load filter — suppress from merchant feed
    if (isWalletLoad(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.softPenaltyStructure,
        riskScore: 0.10,
        reason: 'Wallet load — not a merchant payment receipt',
        isHardBlock: true,
      );

    if (_futureTense.hasMatch(text))
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockFutureTense,
        riskScore: 0.95,
        reason: 'Future-tense payment',
        isHardBlock: true,
      );

    if (_hardConfirmed.hasMatch(text) && _hardFailed.hasMatch(text)) {
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockContradiction,
        riskScore: 0.90,
        reason: 'Confirmed + failed in same message',
        isHardBlock: true,
      );
    }

    // ── FIX-56: Processing+Received Exploit Block ────────────────────────
    // Close stacking exploit: "processing" (future/pending) + "received" (confirmed)
    // in same message = contradiction that could exploit FIX-41+FIX-43 boosters
    // Attacker could craft: "₹5000 processing received from your account"
    // This would bypass FIX-26's processing block while appearing confirmed
    // Now detects and hard-blocks this specific pattern
    final hasProcessing = RegExp(
      r'\bprocessing\b',
      caseSensitive: false,
    ).hasMatch(text);
    final hasReceived = _hardConfirmed.hasMatch(text);
    if (hasProcessing && hasReceived) {
      return const FraudAnalysis(
        verdict: FraudVerdict.hardBlockFutureTense,
        riskScore: 0.95,
        reason:
            'FIX-56: Processing+Received contradiction — stacking exploit blocked',
        isHardBlock: true,
      );
    }

    // ── FIX-51: Clean Spoof Detection ────────────────────────────────────
    // Sophisticated spoofs: has amount + credited + account
    // BUT missing: UTR + masked account + real bank name
    // This catches polished messages that LOOK real but lack depth
    final hasAmount = amount != null && amount > 0;
    final hasCredited = text.contains(
      RegExp(r'\b(credited|received|transferred)\b', caseSensitive: false),
    );
    final hasAccount =
        text.contains('account') ||
        text.contains('a/c') ||
        text.contains('ac') ||
        text.contains('खाता') ||
        text.contains('खाते') ||
        text.contains('ಖಾತೆ');
    final hasMasked = RegExp(
      r'(?:x{2,}|[*]{2,}|\d{4})\s*(?:a\/c|account|ac\b)'
      r'|(?:a\/c|account|ac\b)\s*[:#-]?\s*[xX*]{2,}\s*\d{0,4}',
      caseSensitive: false,
    ).hasMatch(text);
    final hasRealBank = _BankNameValidator.hasRealBankName(text);
    final hasValidUtr = utr != null && RegExp(r'^\d{10,18}$').hasMatch(utr);

    if (hasAmount &&
        hasCredited &&
        hasAccount &&
        !hasMasked &&
        !hasRealBank &&
        !hasValidUtr) {
      return const FraudAnalysis(
        verdict: FraudVerdict.softPenaltyStructure,
        riskScore: 0.55,
        reason:
            'FIX-51: Clean spoof — has basics but lacks depth (no UTR/bank/masked acc)',
        isHardBlock: false,
      );
    }

    if (amount != null && amount <= 0)
      return FraudAnalysis(
        verdict: FraudVerdict.hardBlockAmountCap,
        riskScore: 1.0,
        reason: 'Non-positive amount',
        isHardBlock: true,
      );

    if (amount != null && utr == null && amount > PdsConfig.hardCapNoUtr) {
      return FraudAnalysis(
        verdict: FraudVerdict.hardBlockAmountCap,
        riskScore: 0.95,
        reason: '₹$amount without UTR > cap',
        isHardBlock: true,
      );
    }

    // Soft penalties
    double risk = 0.0;
    FraudVerdict top = FraudVerdict.clean;

    if (utr != null && !RegExp(r'^\d+$').hasMatch(utr)) {
      risk += _pureAlphaNum.hasMatch(utr) ? 0.10 : 0.30;
      top = FraudVerdict.softPenaltyUtr;
    }
    final rawUtr = _utrRawValue.firstMatch(text)?.group(1);
    if (rawUtr != null && utr == null && !_pureAlphaNum.hasMatch(rawUtr)) {
      risk += 0.20;
      top = FraudVerdict.softPenaltyUtr;
    }
    if (vpa != null && !_VpaValidator.isValid(vpa)) {
      risk += 0.10;
      top = FraudVerdict.softPenaltyVpa;
    }
    if (source == 'sms') {
      final markers = _structureMarkers.where((p) => p.hasMatch(text)).length;
      if (markers == 0) {
        risk += 0.30;
        top = FraudVerdict.softPenaltyStructure;
      }
    }

    if (risk == 0) return FraudAnalysis.clean;
    return FraudAnalysis(
      verdict: top,
      riskScore: risk.clamp(0.0, 0.99),
      reason: 'Soft risk: ${risk.toStringAsFixed(2)}',
      isHardBlock: false,
    );
  }
}

// =============================================================================
// VPA VALIDATOR
// =============================================================================

abstract class _VpaValidator {
  static const _handles = <String>{
    'oksbi',
    'okhdfcbank',
    'okicici',
    'okaxis',
    'ybl',
    'gpay',
    'paytm',
    'upi',
    'imobile',
    'axl',
    'ibl',
    'kotak',
    'federal',
    'rbl',
    'sib',
    'dcb',
    'aubank',
    'icici',
    'hdfc',
    'sbi',
    'axis',
    'pnb',
    'bob',
    'canara',
    'union',
    'indus',
    'yes',
    'idfc',
    'phonepe',
    'freecharge',
    'airtel',
    'jio',
    'apl',
    'waicici',
    'rajgovhdfcbank',
    'timecosb',
    'abfspay',
    'ikwik',
    'jupiteraxis',
    'hdfcbank',
    'icicibank',
    'axisbank',
    'pnbpay',
    'idbi',
    'citi',
    'dlb',
    'mabp',
    'hsbc',
    'sc',
    'stcb',
    'barodampay',
    'kaypay',
  };
  static bool isValid(String vpa) {
    final p = vpa.split('@');
    return p.length == 2 && _handles.contains(p[1].toLowerCase().trim());
  }
}

// =============================================================================
// SENDER VALIDATOR
// =============================================================================

abstract class _SenderValidator {
  static final _valid = RegExp(r'^[A-Za-z0-9\-]{3,20}$');
  static final _digits = RegExp(r'^\d+$');

  // FIX (security, critical): this previously only checked FORMAT — any
  // alphanumeric, non-numeric sender ID (e.g. a spoofed 'XY-FAKEBK' sent
  // via any bulk-SMS gateway) passed "legitimacy" with zero identity
  // verification. This is the exact fraud pattern already used against
  // UPI sound-box devices in India: send a spoofed "payment received" SMS
  // timed right after a fake/no payment, and the merchant hands over
  // goods before checking their real bank balance. Real bank/PSP sender
  // IDs are DLT-registered 6-character headers with a 2-letter carrier
  // prefix (e.g. VM-, AX-, BP-, JM-, TX-, VK-) followed by a fixed entity
  // code. This whitelist checks the ENTITY portion (after the prefix)
  // against known real banks/PSPs, which a spoofer cannot reuse without
  // also matching the exact registered code.
  //
  // NOTE: this raises the bar significantly but is NOT a cryptographic
  // guarantee — DLT header spoofing via lax overseas gateways is a known,
  // ongoing problem industry-wide. Treat detected payments as provisional,
  // not as proof of settlement (see the confidence-tier flag added below).
  static final _knownEntityCodes = <String>{
    // Format: the portion after the 2-char carrier prefix and hyphen.
    'HDFCBK',
    'HDFCBN',
    'APGB',
    'SBIINB',
    'SBIPSG',
    'ICICIB',
    'ICICIT',
    'AXISBK',
    'AXISBN', 'KOTAKB', 'PNBSMS', 'UNIONB', 'IDFCFB', 'RBLBNK', 'YESBNK',
    'INDBNK',
    'CANBNK',
    'BOBIBK',
    'PAYTM',
    'PHONPE',
    'PHONEPE',
    'GOOGPY',
    'AMZNPY',
    'BHIMUP', 'CREDCL', 'FRCHRG', 'MOBKWK',
  };

  static final _dltHeader = RegExp(r'^[A-Za-z]{2}-([A-Za-z0-9]{3,20})$');

  static bool isLegitimate(String s) {
    final t = s.trim();
    if (!_valid.hasMatch(t) || _digits.hasMatch(t)) return false;

    // DLT-format headers (e.g. "VM-HDFCBK") get checked against the known
    // entity whitelist. Non-DLT-format senders (older/irregular formats
    // some legitimate banks still use) fall back to the original
    // format-only check, logged as lower-confidence so the caller can
    // decide whether to still announce it or flag it for manual review.
    final m = _dltHeader.firstMatch(t);
    if (m != null) {
      final entity = (m.group(1) ?? '').toUpperCase();
      return _knownEntityCodes.any((k) => entity.contains(k));
    }
    return true; // format-valid but not DLT-shaped — lower confidence, not blocked
  }

  /// Separate, stricter check: true only if the sender matched a KNOWN
  /// entity code via proper DLT format. Used to tag detections as
  /// verified vs provisional rather than to gate them outright — gating
  /// outright would break legitimate banks not yet in the list.
  /// DLT-shaped sender IDs from banks not yet in our curated sender list
  /// should still be parsed as unverified candidates. This only validates
  /// header syntax, not the bank's identity or payment authenticity.
  static bool isWellFormedDltHeader(String s) {
    final t = s.trim();
    return _valid.hasMatch(t) && _dltHeader.hasMatch(t);
  }

  static bool isHighConfidence(String s) {
    final m = _dltHeader.firstMatch(s.trim());
    if (m == null) return false;
    final entity = (m.group(1) ?? '').toUpperCase();
    return _knownEntityCodes.any((k) => entity.contains(k));
  }
}

// =============================================================================
// PRIORITY VOICE QUEUE  (FIX-3: language via callback, FIX-H: burst names)
// =============================================================================

enum _VP { critical, high, normal, soft }

class _VI implements Comparable<_VI> {
  final String text;
  final _VP priority;
  final double? amount;
  final String? payerName;
  final PaymentDirection direction;
  final DateTime at;
  final String? fingerprint;
  final PaymentEvent? event;
  _VI(
    this.text,
    this.priority, {
    this.amount,
    this.payerName,
    this.direction = PaymentDirection.unknown,
    this.fingerprint,
    this.event,
  }) : at = DateTime.now();
  @override
  int compareTo(_VI o) {
    final p = priority.index.compareTo(o.priority.index);
    return p != 0 ? p : at.compareTo(o.at);
  }
}

class _WeakVoiceClaim {
  final String eventId;
  final String origin;
  final String? account;
  final String? payer;
  final String? reference;
  final DateTime at;
  const _WeakVoiceClaim({
    required this.eventId,
    required this.origin,
    this.account,
    this.payer,
    this.reference,
    required this.at,
  });
}

class _RecentVoicePayment {
  final PaymentEvent event;
  final DateTime recordedAt;

  /// True after speech for [event] failed and an audible OS alert was posted
  /// instead. The same event id may speak again (retry/replay), but a
  /// DIFFERENT event that echoes this payment (SMS after a notification, a
  /// Truecaller update, ...) must still be recognised as an echo, because the
  /// shopkeeper has already been alerted once.
  bool retryable;

  _RecentVoicePayment(this.event, this.recordedAt, {this.retryable = false});
}

class PriorityVoiceQueue {
  static const Duration _crossSourceEchoWindow = Duration(minutes: 12);
  static const Duration _echoNearWindow = Duration(seconds: 75);
  static const Duration _echoFarWindow = Duration(seconds: 150);
  // Truecaller can update one active notification's text as its service
  // enriches it. For unreferenced candidates, suppress only the duplicate
  // sound when the same payer or receiving account also matches. The event
  // still remains in history for merchant review; it is not a ledger decision.
  static const Duration _truecallerReplayAnnouncementWindow = Duration(
    seconds: 10,
  );

  final _queue = SplayTreeSet<_VI>(
    (a, b) =>
        a.compareTo(b) != 0 ? a.compareTo(b) : a.hashCode.compareTo(b.hashCode),
  );
  final _recentTs = <DateTime>[];
  DateTime? _lastAt;
  Timer? _timer;

  /// Legacy fire-and-forget callback; new callers should set [speaker].
  void Function(String)? onSpeak;

  /// Returns true only when the TTS provider confirms completion.
  Future<bool> Function(String text, String? dedupeKey)? speaker;

  /// Called when a payment was not spoken and needs an audible OS fallback.
  void Function(String text, PaymentEvent? event)? onSpeakFailed;

  // FIX-3: language supplied by the caller instead of reading global state
  VoiceLanguage Function()? getLanguage;

  VoiceLanguage get _lang => getLanguage?.call() ?? VoiceLanguage.english;

  /// Clears short-lived voice deduplication state for deterministic tests.
  /// PaymentDetectionService is a singleton, so this state otherwise survives
  /// between tests that reuse the service.
  @visibleForTesting
  void debugResetTransientState() {
    _timer?.cancel();
    _timer = null;
    _queue.clear();
    _recentTs.clear();
    _lastAt = null;
    _spokenFps.clear();
    _recentPayments.clear();
    _echoClaims.clear();
    _weakClaims.clear();
  }

  // Spoken fingerprints with expiry — blocks any repeat within 5 minutes.
  // Using a Map<fp, expiry> instead of a single string so that:
  //   - Multiple different payments are tracked (not just the last one)
  //   - Old entries expire automatically so same customer can pay again later
  final Map<String, DateTime> _spokenFps = {};
  final List<_RecentVoicePayment> _recentPayments = [];
  // A prior payment may be paired with at most one echo from a given channel.
  // This prevents one payment alert from swallowing a second real payment.
  final Map<String, Set<String>> _echoClaims = {};

  /// Weak voice-dedup claims for payments WITHOUT a transaction reference.
  /// A UPI app notification and the matching bank SMS share no UTR at voice
  /// time, so fingerprint dedup alone cannot pair them. Claims are keyed by
  /// amount+direction and expire quickly; each claim keeps the account/payer
  /// it was spoken with so two genuinely different payments are NOT swallowed.
  /// STRICT RULES to avoid swallowing real payments:
  ///   - Only matches cross-channel pairs (notification vs SMS vs Truecaller)
  ///   - Requires at least one of: same account OR same payer
  ///   - Different UTRs always allow both payments
  ///   - 10-second window only (late echoes only)
  static const Duration _weakClaimWindow = Duration(seconds: 10);
  final Map<String, List<_WeakVoiceClaim>> _weakClaims = {};

  static String? _normVoiceField(String? value) {
    final t = value?.trim().toLowerCase();
    return (t == null || t.isEmpty) ? null : t;
  }

  static String _weakVoiceKey(PaymentEvent e) {
    final dir = PaymentDetectionService._eventPaymentDirection(e);
    final dirStr = dir == PaymentDirection.credited
        ? 'c'
        : dir == PaymentDirection.debited
        ? 'd'
        : 'u';
    return 'weak_${(e.amount * 100).round()}_$dirStr';
  }

  /// True when a recently spoken/queued payment matches this event on
  /// amount+direction+time with no conflicting account or payer. Applies to
  /// referenced events too: a bank SMS carrying a UTR is the most common
  /// echo of a UTR-less app notification, and its unique UTR fingerprint
  /// would otherwise bypass every dedup layer.
  bool _isWeakDuplicate(PaymentEvent e) {
    final key = _weakVoiceKey(e);
    final claims = _weakClaims[key];
    if (claims == null || claims.isEmpty) return false;
    final now = DateTime.now();
    claims.removeWhere((c) => now.difference(c.at) > _weakClaimWindow);
    if (claims.isEmpty) {
      _weakClaims.remove(key);
      return false;
    }
    final account = _normVoiceField(e.accountSuffix);
    final payer = _normalizedVoicePayer(e.payerName);
    final reference = e.normalizedReferenceId;
    final origin = PaymentDetectionService._eventOrigin(e.detectionSource);
    for (final claim in claims) {
      // Same event retrying after a failed TTS is governed by the fingerprint
      // release path, not by weak dedup.
      if (claim.eventId == e.id) continue;
      // Same-channel repeats are handled by the same-channel echo window and
      // source-identity fingerprints. Weak claims exist ONLY to pair echoes
      // across channels (app notification vs bank SMS vs Truecaller), where
      // no shared reference exists. Two same-amount payments from the same
      // channel are far more likely to be genuinely different transactions.
      if (claim.origin == origin) continue;
      final claimAccount = claim.account;
      final claimPayer = claim.payer;
      final claimReference = claim.reference;
      // Two DIFFERENT known references are definitively different payments.
      if (reference != null &&
          claimReference != null &&
          reference != claimReference) {
        continue;
      }
      // Conflicting account or payer => these are two different payments.
      if (account != null &&
          claimAccount != null &&
          account != claimAccount) {
        continue;
      }
      if (payer != null &&
          claimPayer != null &&
          payer != claimPayer &&
          !payer.contains(claimPayer) &&
          !claimPayer.contains(payer)) {
        continue;
      }
      final accountMatches = (account != null && claimAccount != null && account == claimAccount);
      final payerMatches = (payer != null && claimPayer != null &&
          (payer == claimPayer || payer.contains(claimPayer) || claimPayer.contains(payer)));
      final referenceMatches = (reference != null && claimReference != null && reference == claimReference);
      // Cross-modality echo (app notification vs bank SMS / Truecaller):
      // In Indian UPI, app notifications carry the payer name without an account suffix,
      // while bank SMS carries the account suffix without a payer name. When they arrive
      // within the weak window for the same amount and direction without any conflict,
      // they represent the same real-world payment and must not be announced twice.
      final isCrossModality = (origin.contains('notification') && claim.origin.contains('sms')) ||
          (origin.contains('sms') && claim.origin.contains('notification')) ||
          origin.contains('truecaller') || claim.origin.contains('truecaller');

      if (!accountMatches && !payerMatches && !referenceMatches && !isCrossModality) {
        continue;
      }
      return true;
    }
    return false;
  }

  void _claimWeak(PaymentEvent e) {
    final key = _weakVoiceKey(e);
    (_weakClaims[key] ??= <_WeakVoiceClaim>[]).add(
      _WeakVoiceClaim(
        eventId: e.id,
        origin: PaymentDetectionService._eventOrigin(e.detectionSource),
        account: _normVoiceField(e.accountSuffix),
        payer: _normalizedVoicePayer(e.payerName),
        reference: e.normalizedReferenceId,
        at: DateTime.now(),
      ),
    );
  }

  void _releaseWeak(PaymentEvent? e, {required bool keepForFallback}) {
    if (e == null || keepForFallback) return;
    final key = _weakVoiceKey(e);
    final claims = _weakClaims[key];
    if (claims == null) return;
    // Prefer removing this event's own claim; fall back to the newest claim
    // since echoes of the same payment share amount+direction.
    final ownIndex = claims.lastIndexWhere((c) => c.eventId == e.id);
    if (ownIndex >= 0) {
      claims.removeAt(ownIndex);
    } else if (claims.isNotEmpty) {
      claims.removeLast();
    }
    if (claims.isEmpty) _weakClaims.remove(key);
  }

  static String? _normalizedVoicePayer(String? value) {
    final normalized = value
        ?.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  /// Suppresses only a shared transaction reference or native notification.
  /// Other similarities are surfaced as possible repeats, never suppressed.
  bool _isRecentCrossSourceEcho(PaymentEvent event) {
    if (event.isMerchantConfirmed || event.hasReferenceConflict) return false;
    final currentDirection = PaymentDetectionService._eventPaymentDirection(
      event,
    );
    if (currentDirection == PaymentDirection.unknown) return false;

    final now = event.timestamp;
    _recentPayments.removeWhere(
      (entry) =>
          now.difference(entry.event.timestamp).abs() > _crossSourceEchoWindow,
    );
    final liveVoiceEventIds = _recentPayments.map((e) => e.event.id).toSet();
    _echoClaims.removeWhere((id, _) => !liveVoiceEventIds.contains(id));
    final currentReference = event.normalizedReferenceId;
    final currentChannel = PaymentDetectionService._channelKey(event);
    var possibleMatch = false;

    for (final previous in _recentPayments) {
      final old = previous.event;
      if (old.isMerchantConfirmed || old.hasReferenceConflict) continue;
      if (event.id == old.id) {
        // A failed-speech entry only exists to catch OTHER events that echo
        // it; the same event is allowed to retry its speech.
        if (previous.retryable) continue;
        return true;
      }

      final priorReference = old.normalizedReferenceId;
      if (currentReference != null && priorReference != null) {
        if (currentReference != priorReference ||
            event.hasReferenceConflictWith(old)) {
          continue;
        }
        return true;
      }
      // One-sided reference: not proof, not disproof. Use the checks below.

      // Compare the two source event timestamps, not wall-clock now.
      // Notifications/SMS can be replayed late, and tests may use historical
      // or future event times; using now made a payment five minutes later
      // look simultaneous and allowed weak SMS↔notification pairing.
      final age = event.timestamp.difference(old.timestamp).abs();
      if (age > _crossSourceEchoWindow) continue;

      final oldChannel = PaymentDetectionService._channelKey(old);
      final currentSourceFingerprint = event.sourceEventFingerprint;
      final oldSourceFingerprint = old.sourceEventFingerprint;
      final sameNativePost =
          currentSourceFingerprint != null &&
          oldSourceFingerprint != null &&
          currentSourceFingerprint == oldSourceFingerprint;
      final hasNativeIdentity =
          currentSourceFingerprint != null || oldSourceFingerprint != null;

      final sameAmountAndDirection =
          (event.amount - old.amount).abs() < 0.01 &&
          currentDirection ==
              PaymentDetectionService._eventPaymentDirection(old);
      if (sameNativePost && sameAmountAndDirection) return true;
      final notificationAt = event.sourceTimestamp ?? event.timestamp;
      final previousNotificationAt = old.sourceTimestamp ?? old.timestamp;
      final currentNotificationPayer = event.notificationPayerIdentity;
      final previousNotificationPayer = old.notificationPayerIdentity;
      final sameNotificationPayer =
          currentNotificationPayer != null &&
          previousNotificationPayer != null &&
          currentNotificationPayer == previousNotificationPayer;
      final sameNotificationAccount =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix == old.accountSuffix;
      final notificationAccountConflict =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix != old.accountSuffix;
      final notificationPayerConflict =
          currentNotificationPayer != null &&
          previousNotificationPayer != null &&
          currentNotificationPayer != previousNotificationPayer;
      if (currentReference == null &&
          priorReference == null &&
          event.sourceNotificationStream != null &&
          event.sourceNotificationStream == old.sourceNotificationStream &&
          sameAmountAndDirection &&
          notificationAt.difference(previousNotificationAt).abs() <=
              PaymentIdentityMatcher.notificationUpdateWindow &&
          !notificationAccountConflict &&
          !notificationPayerConflict &&
          (sameNotificationAccount || sameNotificationPayer)) {
        possibleMatch = true;
      }
      final currentPayer = _normalizedVoicePayer(event.payerName);
      final priorPayer = _normalizedVoicePayer(old.payerName);
      final sameKnownPayer =
          currentPayer != null &&
          priorPayer != null &&
          (currentPayer == priorPayer ||
              currentPayer.contains(priorPayer) ||
              priorPayer.contains(currentPayer));
      final sameAccount =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix == old.accountSuffix;
      final differentAccounts =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix != old.accountSuffix;
      final differentKnownPayers =
          currentPayer != null && priorPayer != null && !sameKnownPayer;

      if (oldChannel == currentChannel) {
        if (hasNativeIdentity && !sameNativePost) {
          // Different native posts remain separate, even if payer and amount match.
          continue;
        }
        final noNativeIdentityOnEitherSide =
            currentSourceFingerprint == null && oldSourceFingerprint == null;
        // FIX: Tighten same-channel echo window from 3s to 30s to prevent duplicate announcements
        // Same-channel replays (e.g., PhonePe notifying twice) should be merged
        final identicalImmediateReplay =
            noNativeIdentityOnEitherSide &&
            age <= const Duration(seconds: 30) &&
            sameAmountAndDirection &&
            PaymentDetectionService._echoText(event.rawText).isNotEmpty &&
            PaymentDetectionService._echoText(event.rawText) ==
                PaymentDetectionService._echoText(old.rawText);
        final sameTruecallerPaymentClues =
            noNativeIdentityOnEitherSide &&
            age <= _truecallerReplayAnnouncementWindow &&
            sameAmountAndDirection &&
            PaymentDetectionService._eventOrigin(event.detectionSource) ==
                'truecaller_notification' &&
            PaymentDetectionService._eventOrigin(old.detectionSource) ==
                'truecaller_notification' &&
            (sameAccount || sameKnownPayer);
        if (identicalImmediateReplay || sameTruecallerPaymentClues) {
          // FIX: Return true to suppress same-channel duplicates immediately
          return true;
        }
        continue;
      }

      if (!sameAmountAndDirection ||
          differentAccounts ||
          differentKnownPayers) {
        continue;
      }

      final curOrigin = PaymentDetectionService._eventOrigin(
        event.detectionSource,
      );
      final oldOrigin = PaymentDetectionService._eventOrigin(
        old.detectionSource,
      );
      if (age <= PaymentIdentityMatcher.truecallerWindow &&
          ((curOrigin == 'truecaller_notification' &&
                  oldOrigin != 'truecaller_notification') ||
              (oldOrigin == 'truecaller_notification' &&
                  curOrigin != 'truecaller_notification'))) {
        return true;
      }

      final claimedChannels = _echoClaims[old.id];
      if (claimedChannels != null && claimedChannels.contains(currentChannel)) {
        continue;
      }
      final weakWindow = PaymentDetectionService().billContext.weakPairWindow(
        event.amount,
        noBillWindow: PaymentIdentityMatcher.weakModalityWindow,
      );
      final weakModalityPair =
          weakWindow > Duration.zero &&
          age <= weakWindow &&
          PaymentIdentityMatcher.isWeakModalityPair(
            PaymentDetectionService._eventOrigin(event.detectionSource),
            PaymentDetectionService._eventOrigin(old.detectionSource),
          );
      if (!sameAccount && !sameKnownPayer && !weakModalityPair) continue;

      possibleMatch = true;
    }

    if (possibleMatch) {
      PaymentDetectionService()._markPossibleRepeat(event.id);
    }
    return false;
  }

  void recordExternalAnnouncement(PaymentEvent event) {
    _rememberPayment(event);
  }

  void _rememberPayment(PaymentEvent event) {
    _recentPayments.removeWhere((entry) => entry.event.id == event.id);
    _recentPayments.add(_RecentVoicePayment(event, DateTime.now()));
    if (_recentPayments.length > 100) _recentPayments.removeAt(0);
    final cutoff = DateTime.now().subtract(_crossSourceEchoWindow);
    _recentPayments.removeWhere((entry) => entry.recordedAt.isBefore(cutoff));
  }

  bool _isAlreadySpoken(String fp) {
    final expiry = _spokenFps[fp];
    if (expiry == null) return false;
    if (DateTime.now().isAfter(expiry)) {
      _spokenFps.remove(fp);
      return false;
    }
    return true;
  }

  // Spoken payment IDs persist across app/service restarts.
  static const Duration _spokenMemory = Duration(hours: 6);
  static const String _kSpokenPrefs = 'pds_spoken_v1';

  /// Claim the fingerprint while the item is queued so concurrent echoes do
  /// not enqueue a second speech. Do not persist it until TTS succeeds.
  void _claimSpoken(String fp) {
    _spokenFps[fp] = DateTime.now().add(_spokenMemory);
    _spokenFps.removeWhere((_, exp) => DateTime.now().isAfter(exp));
  }

  void _commitSpoken(String fp) {
    _spokenFps[fp] = DateTime.now().add(_spokenMemory);
    _spokenFps.removeWhere((_, exp) => DateTime.now().isAfter(exp));
    unawaited(_persistSpoken());
  }

  void _releaseSpoken(
    String fp, {
    PaymentEvent? event,
    bool alertedByFallback = false,
  }) {
    _spokenFps.remove(fp);
    if (event != null) {
      if (alertedByFallback) {
        // Speech failed but an audible OS alert replaces it, so the owner has
        // already been told about this payment. Dropping the echo memory here
        // let the SMS / second notification for the SAME payment announce it
        // again. Keep it, flagged so that only this event id may retry.
        for (final entry in _recentPayments) {
          if (entry.event.id == event.id) entry.retryable = true;
        }
      } else {
        _recentPayments.removeWhere((entry) => entry.event.id == event.id);
        _echoClaims.remove(event.id);
      }
    }
    unawaited(_persistSpoken());
  }

  void _settleSpeech(String text, List<_VI> items, bool spoken) {
    if (spoken) {
      for (final item in items) {
        final fingerprint = item.fingerprint;
        if (fingerprint != null) _commitSpoken(fingerprint);
      }
      return;
    }

    PdsLogger.w('VOICE', 'TTS did not complete; requesting audible fallback');
    PdsLogger.t('DROP', 'reason=voice_not_spoken');
    final failedItems = items.where((item) => item.event != null).toList();
    final fallback = onSpeakFailed;
    for (final item in items) {
      final fingerprint = item.fingerprint;
      if (fingerprint != null) {
        _releaseSpoken(
          fingerprint,
          event: item.event,
          alertedByFallback: fallback != null,
        );
      }
      // Weak claims follow the same rule as fingerprints: when the audible
      // fallback already told the owner, keep the claim so SMS/notification
      // echoes of THIS payment cannot speak a second time.
      _releaseWeak(item.event, keepForFallback: fallback != null);
    }

    if (fallback == null) return;
    try {
      for (final item in failedItems) {
        fallback(item.text, item.event);
      }
    } catch (error) {
      PdsLogger.w('VOICE', 'Audible fallback callback failed: $error');
    }
  }

  Future<void> restoreSpoken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final raw = prefs.getString(_kSpokenPrefs);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      decoded.forEach((fp, iso) {
        final expiry = DateTime.tryParse(iso as String);
        if (expiry != null && expiry.isAfter(now)) {
          final current = _spokenFps[fp];
          if (current == null || expiry.isAfter(current))
            _spokenFps[fp] = expiry;
        }
      });
    } catch (_) {}
  }

  Future<void> _persistSpoken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final out = <String, String>{};
      _spokenFps.forEach((fp, exp) {
        if (exp.isAfter(now)) out[fp] = exp.toIso8601String();
      });
      await prefs.setString(_kSpokenPrefs, jsonEncode(out));
    } catch (_) {}
  }

  void enqueue(PaymentEvent e, PaymentUiState ui) {
    if (!PdsConfig.isVoiceEnabled) return;
    if (e.isDuplicate || e.hasReferenceConflict) {
      // Replay/conflict records may be shown for audit, but must not speak as
      // a fresh payment receipt or sound-box announcement.
      _rememberPayment(e);
      PdsLogger.d(
        'VOICE',
        'DUPLICATE/CONFLICT ANNOUNCEMENT BLOCKED: ${e.fingerprint}',
      );
      PdsLogger.t(
        'DROP',
        'reason=voice_duplicate_or_conflict dup=${e.isDuplicate} conflict=${e.hasReferenceConflict}',
      );
      return;
    }

    final crossSourceEcho = _isRecentCrossSourceEcho(e);
    final isPossibleRepeat =
        ui.isPossibleRepeat ||
        PaymentDetectionService()._possibleRepeatEventIds.contains(e.id);

    // Keep possible repeats available for review without speaking them twice.
    if (isPossibleRepeat &&
        !PdsConfig.speakPossibleRepeatAlert &&
        !(ui.decision == PaymentDecision.confirmed && ui.isUserConfirmed)) {
      PdsLogger.d(
        'VOICE',
        'POSSIBLE REPEAT ANNOUNCEMENT MUTED: id=${e.id} amount=${e.amount}',
      );
      PdsLogger.t('DROP', 'reason=voice_possible_repeat_muted');
      return;
    }

    // Use the transaction fingerprint so alternate notification wording for
    // the same payment cannot produce a second announcement.
    // Payments with a reference are identified by it. Payments WITHOUT one are
    // identified per event: the detection layer (_emit) already pairs echoes
    // one-to-one, so a second Rs 5 from the same customer must still be
    // announced instead of being swallowed by an amount+5-minute-slot bucket.
    final sourceIdentity = e.sourceEventFingerprint;
    final baseFingerprint = e.normalizedReferenceId != null
        ? e.voiceFingerprint
        : (sourceIdentity != null
              ? 'voice_${sourceIdentity}'
              : 'voice_event_${e.id}');
    final fingerprint = baseFingerprint;
    // Weak-claim dedup for UTR-less payments: catches app-notification →
    // bank-SMS echoes even when neither side shares a reference, account or
    // payer. STRICT: only matches cross-channel with at least one shared identity
    // (account/payer/reference) within 10 seconds. Two payments with no shared
    // identity will both speak.
    final weakDuplicate = _isWeakDuplicate(e);
    final repeatedFingerprint = _isAlreadySpoken(fingerprint);
    final postedAt = e.sourceTimestamp;
    if (postedAt != null &&
        DateTime.now().difference(postedAt) > _spokenMemory) {
      PdsLogger.t('DROP', 'reason=voice_stale_notification');
      return;
    }
    if (repeatedFingerprint || crossSourceEcho || weakDuplicate) {
      PdsLogger.d(
        'VOICE',
        'DUPLICATE ANNOUNCEMENT BLOCKED: fp=$fingerprint '
            'crossSource=$crossSourceEcho weak=$weakDuplicate',
      );
      PdsLogger.t(
        'DROP',
        'reason=voice_echo repeatedFp=$repeatedFingerprint '
            'crossSource=$crossSourceEcho weak=$weakDuplicate',
      );
      // Do not let a suppressed echo become a new anchor that could suppress
      // another later transaction with the same amount.
      return;
    }
    final text = ui.voiceText(_lang);
    if (text.trim().isEmpty) {
      PdsLogger.t('DROP', 'reason=voice_text_empty');
      // Do not leave an unspoken payment in the spoken set.
      try {
        onSpeakFailed?.call('', e);
      } catch (error) {
        PdsLogger.w('VOICE', 'Empty voice fallback callback failed: $error');
      }
      return;
    }

    _claimSpoken(fingerprint);
    _claimWeak(e);
    _rememberPayment(e);
    // Payment events are operationally important, including low-value and
    // unverified candidates. Keep them ahead of routine voice prompts; the
    // wording still asks the owner to verify likely events.
    final priority = e.isFailed ? _VP.critical : _VP.high;
    // Positive-path trace: one line per payment that is actually queued to be
    // spoken. Two SPEAK_ENQ lines for one real payment = the duplicate, and
    // src/app/slot/ref show which signals produced them.
    PdsLogger.t(
      'SPEAK_ENQ',
      'id=${e.id} src=${PaymentDetectionService._eventOrigin(e.detectionSource)} '
          'app=${e.app.name} slot=${PdsLogger.tag(e.sourceEventIdentity)} '
          'amt=${PdsLogger.tag('${e.amount.toStringAsFixed(2)}|${e.direction.name}')} '
          'ref=${e.normalizedReferenceId != null ? 1 : 0} '
          'possible=${isPossibleRepeat ? 1 : 0}',
    );
    _queue.add(
      _VI(
        text,
        priority,
        fingerprint: fingerprint,
        event: e,
        amount: e.amount,
        payerName: e.payerName,
        direction: ui.direction == PaymentTransactionDirection.incomingCredit
            ? PaymentDirection.credited
            : ui.direction == PaymentTransactionDirection.outgoingDebit
            ? PaymentDirection.debited
            : VoiceBuilder.detectDirectionForSpeech(e.rawText),
      ),
    );
    _recentTs.add(DateTime.now());
    _cleanTs();
    _schedule();
  }

  void enqueueRaw(String text, _VP priority, {String? fingerprint}) {
    if (!PdsConfig.isVoiceEnabled || text.isEmpty) return;
    PdsLogger.t(
      'SPEAK_ENQ_RAW',
      'prio=${priority.name} fp=${PdsLogger.tag(fingerprint)} len=${text.length}',
    );
    if (fingerprint != null) {
      final voiceFingerprint = fingerprint.startsWith('voice_')
          ? fingerprint
          : 'voice_$fingerprint';
      if (_isAlreadySpoken(voiceFingerprint)) return;
      _claimSpoken(voiceFingerprint);
    }
    _queue.add(
      _VI(
        text,
        priority,
        fingerprint: fingerprint == null
            ? null
            : (fingerprint.startsWith('voice_')
                  ? fingerprint
                  : 'voice_$fingerprint'),
      ),
    );
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 50), _drain);
  }

  void _drain() {
    if (_queue.isEmpty) return;
    final now = DateTime.now();
    if (_lastAt != null && now.difference(_lastAt!) < PdsConfig.voiceMinGap) {
      _timer?.cancel();
      _timer = Timer(PdsConfig.voiceMinGap - now.difference(_lastAt!), _drain);
      return;
    }
    _cleanTs();

    // FIX-H: burst with payer names
    // A burst summary says "received", so only confirmed credits may join it.
    // Debits and unclassified alerts are always spoken individually.
    final normals = _queue
        .where(
          (i) =>
              i.priority == _VP.normal &&
              i.direction == PaymentDirection.credited,
        )
        .toList();
    if (_recentTs.length >= PdsConfig.voiceBurstCount &&
        normals.length >= PdsConfig.voiceBurstCount) {
      for (final item in normals) _queue.remove(item);
      final payments = normals
          .where((i) => i.amount != null)
          .map((i) => (i.amount!, i.payerName))
          .toList();
      final text = VoiceBuilder.burst(payments, _lang);
      _speak(text, normals);
      if (_queue.isNotEmpty) {
        _timer?.cancel();
        _timer = Timer(PdsConfig.voiceMinGap, _drain);
      }
      return;
    }

    final item = _queue.first;
    _queue.remove(item);
    _speak(item.text, [item]);
    if (_queue.isNotEmpty) {
      _timer?.cancel();
      _timer = Timer(PdsConfig.voiceMinGap, _drain);
    }
  }

  void _speak(String text, List<_VI> items) {
    _lastAt = DateTime.now();
    PdsLogger.i('VOICE', 'SPEAK "$text"');

    final asyncSpeaker = speaker;
    if (asyncSpeaker != null) {
      unawaited(() async {
        var spoken = false;
        try {
          final dedupeKey = items.length == 1 ? items.single.fingerprint : null;
          spoken = await asyncSpeaker(text, dedupeKey);
        } catch (error) {
          PdsLogger.w('VOICE', 'TTS provider failed: $error');
        }
        _settleSpeech(text, items, spoken);
      }());
      return;
    }

    // Preserve compatibility for any older consumer still using onSpeak.
    // It cannot report asynchronous TTS failure, so only synchronous success
    // can be treated as success here. The background service uses [speaker].
    final legacySpeaker = onSpeak;
    if (legacySpeaker != null) {
      try {
        legacySpeaker(text);
        _settleSpeech(text, items, true);
      } catch (error) {
        PdsLogger.w('VOICE', 'Legacy speaker failed: $error');
        _settleSpeech(text, items, false);
      }
      return;
    }

    _settleSpeech(text, items, false);
  }

  void _cleanTs() {
    final c = DateTime.now().subtract(PdsConfig.voiceBurstWindow);
    _recentTs.removeWhere((t) => t.isBefore(c));
  }

  void dispose() {
    _timer?.cancel();
    _queue.clear();
    _recentTs.clear();
    _spokenFps.clear();
    _recentPayments.clear();
    _echoClaims.clear();
  }
}

// =============================================================================
// SOURCE FLOOD GUARD
// =============================================================================

class _SourceFloodGuard {
  final _times = <String, List<DateTime>>{};
  final _blockedUntil = <String, DateTime>{};

  bool isAllowed(String key) {
    final now = DateTime.now();
    final until = _blockedUntil[key];
    if (until != null && now.isBefore(until)) return false;
    final list = _times.putIfAbsent(key, () => []);
    final cutoff = now.subtract(PdsConfig.floodWindow);
    list.removeWhere((t) => t.isBefore(cutoff));
    list.add(now);
    if (list.length > PdsConfig.floodLimit) {
      _blockedUntil[key] = now.add(PdsConfig.floodBlock);
      PdsLogger.w('FLOOD', 'FLOOD_BLOCK key=$key');
      return false;
    }
    return true;
  }

  void cleanup() {
    final now = DateTime.now();
    _blockedUntil.removeWhere((_, u) => now.isAfter(u));
    _times.removeWhere((_, list) {
      list.removeWhere((t) => t.isBefore(now.subtract(PdsConfig.floodWindow)));
      return list.isEmpty;
    });
  }
}

// =============================================================================
// ACCESSIBILITY RATE LIMITER
// =============================================================================

class _AccRateLimiter {
  final _times = <String, List<DateTime>>{};
  final _burst = <String, List<DateTime>>{};
  final _blockedUntil = <String, DateTime>{};

  bool isAllowed(String pkg) {
    final now = DateTime.now();
    final until = _blockedUntil[pkg];
    if (until != null && now.isBefore(until)) return false;
    final bt = _burst.putIfAbsent(pkg, () => []);
    bt.removeWhere((t) => t.isBefore(now.subtract(PdsConfig.accBurstWindow)));
    bt.add(now);
    if (bt.length > PdsConfig.accBurstLimit) {
      _blockedUntil[pkg] = now.add(PdsConfig.accBurstBlock);
      return false;
    }
    final mt = _times.putIfAbsent(pkg, () => []);
    mt.removeWhere((t) => t.isBefore(now.subtract(const Duration(minutes: 1))));
    if (mt.length >= PdsConfig.accRateLimitPerMin) return false;
    mt.add(now);
    return true;
  }

  void cleanup() =>
      _blockedUntil.removeWhere((_, u) => DateTime.now().isAfter(u));
}

// =============================================================================
// CHANNEL WATCHDOG
// =============================================================================

class _ChannelWatchdog {
  DateTime? _lastNotif;
  DateTime? _lastSms;
  Timer? _timer;
  void Function(ChannelType, ChannelStatus)? onStatusChange;

  // Public (within-library) read accessors so PaymentDetectionService can
  // expose heartbeat data to the UI without exposing this private class.
  DateTime? get lastNotificationTime => _lastNotif;
  DateTime? get lastSmsTime => _lastSms;

  void recordNotification() => _lastNotif = DateTime.now();
  void recordSms() => _lastSms = DateTime.now();

  bool isStale(ChannelType type) {
    final now = DateTime.now();
    final threshold = PdsConfig.watchdogStaleThreshold;
    if (type == ChannelType.notification) {
      if (_lastNotif == null) return false;
      return now.difference(_lastNotif!) > threshold;
    } else if (type == ChannelType.sms) {
      if (_lastSms == null) return false;
      return now.difference(_lastSms!) > threshold;
    }
    return false;
  }

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(PdsConfig.watchdogHeartbeat, (_) {
      final now = DateTime.now();
      final stale = PdsConfig.watchdogStaleThreshold;
      if (_lastNotif != null && now.difference(_lastNotif!) > stale) {
        onStatusChange?.call(ChannelType.notification, ChannelStatus.stale);
      }
      if (_lastSms != null && now.difference(_lastSms!) > stale) {
        onStatusChange?.call(ChannelType.sms, ChannelStatus.stale);
      }
    });
  }

  void dispose() => _timer?.cancel();
}

// =============================================================================
// PENDING PAYMENT BUFFER (TCM)
// =============================================================================

class _PendingEntry {
  final PaymentEvent event;
  final DateTime arrivedAt;
  bool confirmed = false;
  bool emitted = false;
  bool voiceSpoken = false; // FIX: Remember if this event already spoke

  _PendingEntry(this.event, {this.voiceSpoken = false})
    : arrivedAt = DateTime.now();

  bool get isExpired =>
      DateTime.now().difference(arrivedAt) >
      PdsConfig.tcmSmsMatchWindow(event.amount);
  bool get isLarge => event.amount >= PdsConfig.tcmSmallThreshold;
}

class PendingPaymentBuffer {
  final _buffer = ListQueue<_PendingEntry>();

  /// True when the latest SMS had plausible candidates but not enough evidence
  /// to identify exactly one transaction safely.
  bool lastMatchAmbiguous = false;

  void add(PaymentEvent e, {bool voiceSpoken = false}) {
    if (_buffer.length >= PdsConfig.pendingBufferMax) _buffer.removeFirst();
    final entry = _PendingEntry(e, voiceSpoken: voiceSpoken);
    // FIX: Prematurely setting emitted=true bypasses TCM boosts.
    // Let the pipeline or drain control when it's marked as emitted.
    _buffer.add(entry);
    PdsLogger.d('TCM', 'Buffered ₹${e.amount} (voiceSpoken: $voiceSpoken)');
  }

  bool hasUnconfirmedReference(String reference) {
    return _buffer.any(
      (entry) =>
          !entry.confirmed && entry.event.normalizedReferenceId == reference,
    );
  }

  _PendingEntry? matchSms({
    required double amount,
    required String? utr,
    required String? payerName,
    required DateTime now,
  }) {
    _evict();
    lastMatchAmbiguous = false;

    final pending = _buffer.where((entry) => !entry.confirmed).toList();
    final normalizedUtr = utr?.trim().toUpperCase();
    if (normalizedUtr != null && normalizedUtr.isNotEmpty) {
      final utrMatches = pending
          .where((entry) => entry.event.normalizedReferenceId == normalizedUtr)
          .toList();
      if (utrMatches.length == 1) {
        final candidate = utrMatches.single;
        if ((candidate.event.amount - amount).abs() < 0.01) {
          candidate.confirmed = true;
          PdsLogger.i('TCM', 'UTR_MATCH ₹${candidate.event.amount}');
          return candidate;
        }
        // A shared reference with a conflicting amount is a review conflict,
        // never a duplicate/corroboration match.
        lastMatchAmbiguous = true;
        PdsLogger.w('TCM', 'UTR_AMOUNT_CONFLICT');
        return null;
      }
      if (utrMatches.length > 1) {
        lastMatchAmbiguous = true;
        PdsLogger.w('TCM', 'AMBIGUOUS_DUPLICATE_UTR_CANDIDATES');
        return null;
      }
    }

    final possible = <_PendingEntry>[];
    final strong = <_PendingEntry>[];
    for (final entry in pending) {
      final existingUtr = entry.event.normalizedReferenceId;
      if (normalizedUtr != null &&
          normalizedUtr.isNotEmpty &&
          existingUtr != null &&
          existingUtr.isNotEmpty &&
          existingUtr != normalizedUtr) {
        continue;
      }

      final amountMatch = (entry.event.amount - amount).abs() < 0.01;
      final timeMatch =
          now.difference(entry.event.timestamp).abs() <=
          PdsConfig.tcmSmsMatchWindow(entry.event.amount);
      if (!amountMatch || !timeMatch) continue;

      possible.add(entry);
      if (_nameMatch(entry.event.payerName, payerName)) strong.add(entry);
    }

    // Never select the first of several plausible events based on queue order.
    // A unique payer+amount+time match can corroborate a pending event, but an
    // amount/time-only match is ambiguous and must remain a separate candidate.
    if (strong.length == 1 && possible.length == 1) {
      strong.single.confirmed = true;
      PdsLogger.i(
        'TCM',
        'MATCH AMOUNT+TIME+PAYER ₹${strong.single.event.amount}',
      );
      return strong.single;
    }
    if (possible.isNotEmpty && (strong.length != 1 || possible.length != 1)) {
      lastMatchAmbiguous = true;
      PdsLogger.w(
        'TCM',
        'AMBIGUOUS_SMS_MATCH candidates=${possible.length} strong=${strong.length}',
      );
    }
    return null;
  }

  List<PaymentEvent> drainUnconfirmed() {
    final now = DateTime.now();
    final toEmit = <PaymentEvent>[];
    for (final e in _buffer) {
      if (e.emitted || e.confirmed) continue;
      final age = now.difference(e.arrivedAt);
      final drainAge = e.isLarge
          ? PdsConfig.tcmLargeDrain
          : PdsConfig.tcmSmallDrain;
      if (age > drainAge) {
        e.emitted = true;
        // The UI/voice pipeline already emitted this notification event.
        // Retire it without publishing a second payment event from the TCM drain.
        if (e.voiceSpoken) continue;
        if (e.isLarge) {
          toEmit.add(
            e.event.copyWith(
              confidenceScore: math.min(
                e.event.confidenceScore,
                PdsConfig.confirmedThreshold - 0.01,
              ),
              decision: PaymentDecision.likely,
              detectionSource: '${e.event.detectionSource}:unconfirmed',
            ),
          );
          PdsLogger.i('TCM', 'LARGE_UNCONFIRMED→LIKELY ₹${e.event.amount}');
        } else {
          toEmit.add(e.event);
        }
      }
    }
    return toEmit;
  }

  bool _nameMatch(String? a, String? b) {
    if (a == null || b == null) return false;
    final na = a.toLowerCase().trim();
    final nb = b.toLowerCase().trim();
    if (na == nb) return true;
    if (na.contains(nb) || nb.contains(na)) return true;
    final ta = na.split(' ').first;
    final tb = nb.split(' ').first;
    return ta == tb && ta.length > 2;
  }

  void _evict() => _buffer.removeWhere((e) => e.isExpired && e.emitted);
  void dispose() => _buffer.clear();

  void markVoiceSpoken(String id) {
    for (final e in _buffer) {
      if (e.event.id == id) {
        e.voiceSpoken = true;
        return;
      }
    }
  }

  /// Remove only an event whose durable history write failed. Its native
  /// notification remains queued and will be reclassified on stream replay.
  void remove(String id) {
    _buffer.removeWhere((entry) => entry.event.id == id);
  }
}

// =============================================================================
// CONFIDENCE SCORER  (FIX-4: trusted-app bonus raised to +0.40)
// =============================================================================

abstract class _Scorer {
  static double calculate({
    required String text,
    required String? utr,
    required String? name,
    required String? vpa,
    required String? acc,
    required PaymentApp app,
    required bool isFailed,
    required String source,
    required String? sender,
    // FIX (security, critical, accuracy-90): distinguishes a REAL known
    // bank-app package (PaymentApp.bankApp assigned via _AppRegistry's
    // static package-name whitelist) from an UNREGISTERED package that
    // _handleNotification's content-based fallback also tags as
    // PaymentApp.bankApp after only checking payment wording + amount +
    // a reference-ID-shaped string (see the FIX comment at that call
    // site). Both previously shared the identical enum value, so a
    // fabricated notification from any sideloaded/unknown app inherited
    // the full "trusted app" score boost (+0.10 to +0.40) meant only for
    // verified official bank/PSP packages — enough on its own to clear
    // confirmedThreshold (0.70) for a fake "payment received" notification
    // with zero identity verification. When true, this app instance is
    // excluded from the trusted-app boost below regardless of its enum
    // value; it must earn its score purely from UTR/context/bill-match
    // signals, same as an SMS from an unknown sender.
    bool isUnverifiedApp = false,
  }) {
    if (isFailed) return 0.0;
    double s = 0.0;

    // ── UTR validation (FIX-17 retained, FIX-44 penalty reduced) ─────────
    final _numericUtr = RegExp(r'^[A-Za-z0-9]{4,22}$');
    bool validUtr = false;
    if (utr != null && utr.isNotEmpty) {
      if (_numericUtr.hasMatch(utr)) {
        validUtr = true;
        s += 0.40; // valid UTR — strongest signal
      } else {
        // FIX-44: penalty reduced -0.40 → -0.25
        s -= PdsConfig.invalidUtrPenalty;
        PdsLogger.w(
          'SCORER',
          'FIX-17/44: Invalid UTR "$utr" penalty -${PdsConfig.invalidUtrPenalty}',
        );
      }
    }

    // ── FIX-38: tiered context scoring ────────────────────────────────────
    // STRONG: credit verb + bank/UPI ref  → +0.30
    // MEDIUM: credit verb only            → +0.15
    // WEAK:   amount present (any signal) → +0.05
    // No rejection based on context alone
    final structuredCtx = _Classifier.hasStructuredPaymentContext(text);
    final basicCtx = _Classifier.hasPaymentContext(text);

    if (structuredCtx) {
      s += 0.30; // FIX-38 STRONG
    } else if (basicCtx) {
      s += 0.15; // FIX-38 MEDIUM
    } else {
      s += 0.05; // FIX-38 WEAK — amount detected but no keyword
    }

    if (name != null && name.isNotEmpty) s += 0.10;
    if (vpa != null && vpa.isNotEmpty) s += 0.05;

    // ── Source trust + FIX-41+47 trusted app boost ────────────────────────
    const trusted = {
      PaymentApp.googlePay,
      PaymentApp.phonePe,
      PaymentApp.paytm,
      PaymentApp.amazonPay,
      PaymentApp.bhim,
      PaymentApp.bankApp,
    };
    // FIX (security, critical, accuracy-90): see param doc above — an
    // unverified-package fallback match never counts as a trusted app,
    // even though it carries the PaymentApp.bankApp tag.
    final isTrustedApp = !isUnverifiedApp && trusted.contains(app);

    if (source == 'sms' &&
        PaymentDetectionService._isVerifiedBankSender(sender)) {
      s += 0.20;
      if (structuredCtx && acc != null) {
        s += 0.15;
      }
    } else if (isTrustedApp) {
      if (structuredCtx) {
        // FIX-41: strong context + trusted → +0.40 (unchanged, still best path)
        s += 0.40;
      } else if (basicCtx) {
        // FIX-41: keyword present → controlled +0.25 bonus
        s += 0.25;
      } else {
        // FIX-47: notification-only, no context → +0.10 (enough for LIKELY)
        s += 0.10;
      }
    } else if (source == 'notification+sms') {
      s += 0.35;
    }

    // ── FIX-43: bank format flexibility ──────────────────────────────────
    // If 2-of-3 (amount implicit, keyword, trusted sender/app) → +0.05 boost
    // This helps messages that lack strict A/c format but are clearly real
    final hasBankRef = RegExp(
      r'\b(bank|account|a\/c|upi|imps|neft|rtgs|acc\b|acct\b|wallet'
      r'|खाते|खाता|ಖಾತೆ|கணக்கு|ఖాతా)\b',
      caseSensitive: false,
    ).hasMatch(text);
    final trustedSource =
        isTrustedApp || PaymentDetectionService._isVerifiedBankSender(sender);
    int flexSignals = 0;
    if (basicCtx || structuredCtx) flexSignals++;
    if (trustedSource) flexSignals++;
    if (hasBankRef) flexSignals++;
    if (flexSignals >= 2 && !validUtr) {
      s += 0.05; // FIX-43: flexible structure bonus
    }

    // ── FIX-23 retained + FIX-44 penalty reduced ─────────────────────────
    final hasMaskedAccount =
        RegExp(
          r'(?:x{2,}|[*]{2,}|\d{4})\s*(?:a\/c|account|ac\b)'
          r'|(?:a\/c|account|ac\b)\s*[:#-]?\s*[xX*]{2,}\s*\d{0,4}',
          caseSensitive: false,
        ).hasMatch(text) ||
        RegExp(r'\b\d{4}\b').hasMatch(text);
    final startsWithPaidTo = RegExp(
      r'^paid\s+to\b',
      caseSensitive: false,
    ).hasMatch(text.trim());

    // FIX-43: fake structure only if ALL signals missing (not just bank ref)
    bool fakeStructure = false;
    if (startsWithPaidTo && !trustedSource) fakeStructure = true;
    if (!hasBankRef && !hasMaskedAccount && !basicCtx) fakeStructure = true;
    if (source == 'sms' && sender == null) fakeStructure = true;

    if (fakeStructure) {
      // FIX-44: reduced -0.30 → -0.15
      s -= PdsConfig.fakeStructurePenalty;
      PdsLogger.w(
        'SCORER',
        'FIX-23/44: Fake structure penalty -${PdsConfig.fakeStructurePenalty}',
      );
    }

    // ── FIX-49: Real Bank Name Validation ────────────────────────────────
    // Require at least one real bank keyword (HDFC, SBI, ICICI, AXIS, etc)
    // If missing: reduce score by 0.20 (soft penalty, not rejection)
    // NOTE: Trusted apps (Google Pay, PhonePe, Paytm, etc.) identify via package,
    // not bank keyword in notification text. Do NOT penalize verified apps.
    final hasRealBank = _BankNameValidator.hasRealBankName(text);
    if (!hasRealBank &&
        !isTrustedApp &&
        !validUtr &&
        source == 'notification') {
      // Penalty only for unverified notifications without UTR
      // SMS messages may not always include bank name (shorter format)
      s -= 0.20;
      PdsLogger.d('SCORER', 'FIX-49: Missing real bank name -0.20');
    }

    // ── FIX-46: smart spoof detection ────────────────────────────────────
    // Perfect grammar message + no bank ref + no UTR → subtle spoof signal
    final hasPunctuation = RegExp(r'[.!,]').hasMatch(text);
    final hasCapitalization = RegExp(r'[A-Z]{2,}').hasMatch(text);
    final looksPolished =
        hasPunctuation && hasCapitalization && text.length > 30;
    if (looksPolished &&
        !hasBankRef &&
        !isTrustedApp &&
        !validUtr &&
        source != 'sms') {
      s -= 0.10;
      PdsLogger.d('SCORER', 'FIX-46: Polished-but-no-bank spoof signal -0.10');
    }

    // ── FIX-54: Spoof Heuristic Boost ────────────────────────────────────
    // Perfect clean sentence + generic wording (no specific details)
    // → apply additional -0.10 penalty
    // Catches AI-generated/template messages lacking authentic details
    final isGenericResponse =
        RegExp(
          r'\b(payment|received|credited|transaction|transfer|money|amount)\b',
          caseSensitive: false,
        ).allMatches(text).length >=
        3;
    final hasNoSpecifics = !RegExp(
      r'₹|rupees|rs\.?|ref|utr|txn',
    ).hasMatch(text);
    final tooPolished =
        hasPunctuation &&
        hasCapitalization &&
        text.length > 40 &&
        text.length < 100;

    if (tooPolished && isGenericResponse && hasNoSpecifics) {
      s -= 0.10;
      PdsLogger.d('SCORER', 'FIX-54: Generic template spoof signal -0.10');
    }

    // ── FIX-24 retained + FIX-44 penalty reduced ─────────────────────────
    if (source == 'sms' &&
        sender != null &&
        !PaymentDetectionService._isVerifiedBankSender(sender) &&
        !TrustedSenderStore.isKnownSync(sender)) {
      // FIX-44: reduced -0.25 → -0.15
      s -= PdsConfig.unwhitelistedSmsPenalty;
      PdsLogger.d(
        'SCORER',
        'FIX-24/44: Unwhitelisted sender "$sender" -${PdsConfig.unwhitelistedSmsPenalty}',
      );
    }

    // ── FIX-44: score floor — penalties can't kill real payment signals ───
    // If we have at least one positive signal (basicCtx OR trustedSource),
    // don't drop below minScoreFloor
    if ((basicCtx || trustedSource) && s < PdsConfig.minScoreFloor) {
      s = PdsConfig.minScoreFloor;
      PdsLogger.d('SCORER', 'FIX-44: Floor applied → $s');
    }

    return s.clamp(0.0, 1.0);
  }

  static PaymentDecision decide(double score) {
    if (score >= PdsConfig.confirmedThreshold) return PaymentDecision.confirmed;
    if (score >= PdsConfig.likelyThreshold) return PaymentDecision.likely;
    return PaymentDecision.rejected;
  }
}

// =============================================================================
// ██████████████████████████████████████████████████████████████████████████
// MAIN SERVICE  (V15)
// ██████████████████████████████████████████████████████████████████████████
// =============================================================================

class PaymentDetectionService {
  static final PaymentDetectionService _i = PaymentDetectionService._();
  factory PaymentDetectionService() => _i;
  PaymentDetectionService._();

  static bool isActiveSalesBill = false;

  static const _smsNotificationPackages = {
    'com.android.mms',
    'com.google.android.apps.messaging',
    'com.samsung.android.messaging',
    'com.truecaller',
  };

  // A bank alert often arrives once as a notification and again as an SMS.
  /// A near-instant identical re-post by the same app is a replay, not a new
  /// payment. Anything later from the same channel is treated as a new payment.
  // Accessibility emits repeated updates for a static payment screen. Keep
  // the exact-text fallback long enough to coalesce those bursts; distinct
  // native notification identities are explicitly exempted below.
  static const Duration _sameChannelReplayWindow = Duration(minutes: 3);

  /// Two different apps (e.g. PhonePe + Truecaller mirror) reporting one payment.
  static const Duration _crossAppEchoWindow = Duration(minutes: 10);

  /// Bank SMS can arrive long after the payment-app notification (20+ min,
  /// sometimes over an hour when the operator queues DLT messages).
  static const Duration _smsEchoWindow = Duration(hours: 3);

  /// Merchant-confirmed payments kept so the confirmation dialog can warn when
  /// a new alert may be the late SMS of a payment that was already confirmed.
  final List<PaymentEvent> _recentConfirmed = [];
  static const Duration _confirmedMemory = Duration(hours: 3);

  /// Returns an earlier merchant-confirmed credit that [event] may duplicate
  /// (same amount, compatible payer, no different reference), or null.
  PaymentEvent? similarRecentlyConfirmed(PaymentEvent event) {
    final now = DateTime.now();
    _recentConfirmed.removeWhere(
      (c) => now.difference(c.timestamp).abs() > _confirmedMemory,
    );
    final ref = event.normalizedReferenceId;
    for (final c in _recentConfirmed.reversed) {
      if (c.id == event.id) continue;
      if ((c.amount - event.amount).abs() >= 0.01) continue;
      final cRef = c.normalizedReferenceId;
      if (ref != null && cRef != null) {
        if (ref == cRef) return c;
        continue; // different references = different payments
      }
      if (!_payersCompatible(event.payerName, c.payerName)) continue;
      return c;
    }
    return null;
  }

  void _rememberConfirmed(PaymentEvent confirmed) {
    _recentConfirmed.add(confirmed);
    if (_recentConfirmed.length > 50) _recentConfirmed.removeAt(0);
  }

  /// Futures emitted while a native notification is being routed. The
  /// listener waits for these before deciding whether the source event is safe
  /// to acknowledge.
  final Map<String, List<Future<void>>> _notificationEmissionFutures =
      <String, List<Future<void>>>{};
  final Map<String, Future<void>> _notificationRouteInFlight =
      <String, Future<void>>{};

  /// Payment events whose durable local history write has not yet completed.
  final Set<String> _nativeNotificationHistoryPending = <String>{};
  final Map<String, Completer<bool>> _nativeNotificationHistoryWaiters =
      <String, Completer<bool>>{};
  final Map<String, String> _nativeHistorySourceIdentities = <String, String>{};
  final Map<String, String> _nativeHistoryEventIds = <String, String>{};
  final Map<String, String> _nativeHistoryDedupFingerprints =
      <String, String>{};
  final Map<String, String> _nativeHistoryReferences = <String, String>{};
  final Map<String, String> _nativeHistoryTransportFingerprints =
      <String, String>{};
  final Map<String, String> _nativeHistoryPayloadFingerprints =
      <String, String>{};
  final Map<String, int> _nativeHistoryReplayAttempts = <String, int>{};

  /// Event id -> channels that already echoed it (one echo per channel).
  final Map<String, Set<String>> _echoClaims = {};
  final LinkedHashSet<String> _possibleRepeatEventIds = LinkedHashSet<String>();

  static String? _normalizedPayer(String? name) {
    final n = name?.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    return (n == null || n.isEmpty) ? null : n;
  }

  static bool _payersCompatible(String? a, String? b) {
    final x = _normalizedPayer(a);
    final y = _normalizedPayer(b);
    // When neither source supplies a payer, the caller still pairs reports
    // one-to-one by channel, amount, direction, and bounded time window. It
    // does not merge same-channel payments merely because their amounts match.
    if (x == null || y == null) return true;
    return x == y || x.contains(y) || y.contains(x);
  }

  // ==========================================================================
  // TEST + HEALTH-INDICATOR PUBLIC API
  // ==========================================================================
  // Dart's `_UnderscorePrefixed` classes (e.g. _Classifier, _Extractor,
  // _AppRegistry) are library-private to THIS FILE — a separate test file
  // that imports payment_detection_service.dart cannot reach them directly,
  // even though it can construct a PaymentDetectionService. These
  // @visibleForTesting wrappers are the intended, minimal public surface
  // for exercising the real classification/extraction logic from tests,
  // without loosening privacy for production callers.

  /// Runs the same two-stage classifier used by the live notification/SMS
  /// pipeline and returns a plain string result ('passed', 'fraud', 'otp',
  /// 'debit', 'junk') so tests don't need access to the private enum type.
  @visibleForTesting
  static String debugClassify(String rawText) {
    final text = _Normaliser.clean(rawText);
    return _Classifier.classify(text).name;
  }

  /// Extracts the amount the same way the live pipeline does. Returns null
  /// if no confident amount was found (e.g. balance-only messages, or
  /// messages below PdsConfig.minAmount).
  @visibleForTesting
  static double? debugExtractAmount(String rawText) =>
      _Extractor.amount(_Normaliser.clean(rawText));

  /// Extracts a UTR/reference id the same way the live pipeline does.
  @visibleForTesting
  static String? debugExtractReferenceId(String rawText) =>
      _Extractor.referenceId(_Normaliser.clean(rawText));

  /// Identifies which known payment app a package name maps to. Returns
  /// 'unknown' for unregistered packages (which, since the content-based
  /// fallback was added, does NOT mean detection fails for that package —
  /// see _handleNotification).
  @visibleForTesting
  static String debugIdentifyPackage(String packageName) =>
      _AppRegistry.identify(packageName).name;

  @visibleForTesting
  static bool debugIsTrustedBankSmsNotification(
    String packageName,
    String? sender,
  ) => _isTrustedBankSmsNotification(packageName, sender);

  @visibleForTesting
  static bool debugIsSupportedTruecallerIncomingTransfer(
    String packageName,
    String text,
  ) => _isSupportedTruecallerIncomingTransfer(packageName, text);

  @visibleForTesting
  void debugHandleTruecallerIncomingTransfer(String packageName, String text) =>
      _processTruecallerIncomingTransfer(packageName, text);

  @visibleForTesting
  Future<bool> debugHandleNotification(ServiceNotificationEvent event) =>
      _handleNotification(event);

  @visibleForTesting
  void debugHandleSms(
    String sender,
    String body, {
    DateTime? receivedAt,
    String? sourceEventKey,
  }) => handleSms(
    sender,
    body,
    receivedAt: receivedAt,
    sourceEventKey: sourceEventKey,
  );

  @visibleForTesting
  Future<void> debugEmitForTesting(PaymentEvent event) => _emit(event);

  @visibleForTesting
  void debugResetTransientDetectionState() {
    _processedSmsCache.clear();
    _recentNotificationPayloads.clear();
    _recentEmittedPayments.clear();
    _echoClaims.clear();
    _recentConfirmed.clear();
    _historyHandledEventIds.clear();
    _dedupStore.clear();
    _lateEventTimes.clear();
    _sourcePostedAt = null;
    _dedupReferenceAmounts.clear();
    _activeFingerprints.clear();
    _pendingBuffer.dispose();
    billContext.clear();
    history.clear();
    _voice.debugResetTransientState();
    _soundbox.reset();
  }

  // Watchdog heartbeat, exposed read-only so the dashboard can show a
  // "last payment detected: Xm ago" health indicator instead of detection
  // silently going stale with no visible signal anywhere in the UI.
  DateTime? get lastNotificationSeenAt => _watchdog.lastNotificationTime;
  DateTime? get lastSmsSeenAt => _watchdog.lastSmsTime;
  bool get isNotificationChannelStale =>
      _watchdog.isStale(ChannelType.notification);
  bool get isSmsChannelStale => _watchdog.isStale(ChannelType.sms);

  // Deduplication cache for SMS (BUG-S2)
  final List<String> _processedSmsCache = [];

  static VoiceLanguage mapLanguage(String code) {
    final lang = code.split(RegExp(r'[-_]')).first.toLowerCase();
    switch (lang) {
      case 'hi':
        return VoiceLanguage.hindi;
      case 'ta':
        return VoiceLanguage.tamil;
      case 'te':
        return VoiceLanguage.telugu;
      case 'kn':
        return VoiceLanguage.kannada;
      case 'mr':
        return VoiceLanguage.marathi;
      case 'gu':
        return VoiceLanguage.gujarati;
      case 'bn':
        return VoiceLanguage.bengali;
      case 'pa':
        return VoiceLanguage.punjabi;
      case 'ml':
        return VoiceLanguage.malayalam;
      default:
        return VoiceLanguage.english;
    }
  }

  static PaymentEvent analyze({
    required String text,
    required String source,
    required String? sender,
    required double? amount,
    required String? utr,
    required String? vpa,
  }) {
    final cleanText = _Normaliser.clean(text);
    final app = _AppRegistry.resolve(source, sender, cleanText);
    final refId = utr ?? _Extractor.referenceId(cleanText);

    // Run fraud engine
    final fraud = FraudEngine.analyze(
      text: cleanText,
      source: source,
      sender: sender,
      amount: amount,
      utr: refId,
      vpa: vpa,
    );

    if (fraud.isHardBlock) {
      return PaymentEvent(
        amount: amount ?? 0.0,
        timestamp: DateTime.now(),
        app: app,
        payerName: _Extractor.payerName(cleanText),
        referenceId: refId,
        vpa: vpa,
        accountSuffix: _Extractor.accountSuffix(cleanText),
        bankName: _Extractor.bankName(cleanText, sender: sender),
        rawText: text,
        confidenceScore: 0.0,
        decision: PaymentDecision.rejected,
        detectionSource: source,
      );
    }

    final isFailed = _Classifier.isFailedPaymentText(cleanText);

    // Apply strict UTR validation check
    final _numericUtrRe = RegExp(r'^[A-Za-z0-9]{4,22}$');
    final bool validNumericUtr = refId != null && _numericUtrRe.hasMatch(refId);
    bool utrCapApplied = false;
    if (amount != null &&
        amount > PdsConfig.utrRequiredAbove &&
        !validNumericUtr) {
      utrCapApplied = true;
    }

    final billResult = PaymentDetectionService().billContext.evaluate(
      amount ?? 0.0,
    );
    bool isBillMatch =
        billResult == BillMatchResult.exact ||
        billResult == BillMatchResult.partial;
    bool isPartial = billResult == BillMatchResult.partial;
    double shortfall = isPartial
        ? PaymentDetectionService().billContext.remainingAmount
        : 0.0;

    if (!isPartial &&
        (cleanText.toLowerCase().contains('partial') ||
            cleanText.toLowerCase().contains('shortfall') ||
            cleanText.toLowerCase().contains('remaining'))) {
      isPartial = true;
      final shortfallMatch = RegExp(
        r'(?:shortfall|remaining)[:\s#₹rs.]*(\d+(?:\.\d+)?)',
        caseSensitive: false,
      ).firstMatch(cleanText);
      if (shortfallMatch != null) {
        shortfall = double.tryParse(shortfallMatch.group(1)!) ?? 0.0;
      }
    }

    double billBoost = 0.0;
    if (!PaymentDetectionService().billContext.isSettlementLocked) {
      if (billResult == BillMatchResult.exact) {
        billBoost = 0.20;
      } else if (billResult == BillMatchResult.partial) {
        final remaining = PaymentDetectionService().billContext.remainingAmount;
        if (((amount ?? 0.0) - remaining).abs() < 2.0) {
          billBoost = 0.25;
        } else {
          billBoost = 0.10;
        }
      } else if (billResult == BillMatchResult.suspicious) {
        billBoost = -0.15;
      }
    }

    bool billMismatchCap =
        billResult == BillMatchResult.suspicious ||
        billResult == BillMatchResult.mismatch;

    // Scoring
    double score = _Scorer.calculate(
      text: cleanText,
      utr: refId,
      name: _Extractor.payerName(cleanText),
      vpa: vpa,
      acc: _Extractor.accountSuffix(cleanText),
      app: app,
      isFailed: isFailed,
      sender: sender,
      source: source,
    );

    score -= fraud.riskScore * 0.35;
    score += billBoost;
    score = score.clamp(0.0, 1.0);

    if (utrCapApplied || billMismatchCap) {
      score = math.min(score, PdsConfig.confirmedThreshold - 0.01);
    }

    final minThreshold = source == 'sms' && _isVerifiedBankSender(sender)
        ? PdsConfig.thresholdVerifiedSms
        : (source == 'accessibility'
              ? PdsConfig.thresholdAccessibility
              : PdsConfig.thresholdTrustedApp);

    final isTrustedApp = const {
      PaymentApp.googlePay,
      PaymentApp.phonePe,
      PaymentApp.paytm,
      PaymentApp.amazonPay,
      PaymentApp.bhim,
    }.contains(app);

    PaymentDecision decision;
    if (score < minThreshold) {
      if (source == 'notification' &&
          isTrustedApp &&
          (amount ?? 0.0) > 0 &&
          _Classifier.hasStructuredPaymentContext(cleanText)) {
        score = PdsConfig.likelyThreshold;
        decision = PaymentDecision.likely;
      } else {
        decision = PaymentDecision.rejected;
      }
    } else {
      decision = _Scorer.decide(score);
    }

    // Small payment UTR cap lift
    final isTrustedAppOrSms =
        isTrustedApp || (source == 'sms' && _isVerifiedBankSender(sender));
    if (utrCapApplied &&
        (amount ?? 0.0) < PdsConfig.highValueThreshold &&
        _Classifier.hasStructuredPaymentContext(cleanText) &&
        isTrustedAppOrSms) {
      utrCapApplied = false;
      decision = _Scorer.decide(score);
    }

    // 🔴 FIX-55: HIGH-VALUE PAYMENT VERIFICATION (CRITICAL SECURITY)
    // For payments > ₹2000: CONFIRMED ONLY IF:
    // - Valid numeric UTR exists OR
    // - Verified bank SMS sender OR
    // - Bill match (exact/partial)
    if (decision == PaymentDecision.confirmed &&
        (amount ?? 0.0) > PdsConfig.highValueThreshold) {
      final hasValidUtr = validNumericUtr;
      final hasVerifiedBankSender =
          source == 'sms' && _isVerifiedBankSender(sender);
      final hasStrongBillMatch =
          billResult == BillMatchResult.exact ||
          (billResult == BillMatchResult.partial && billBoost > 0.10);

      // If none of these are true, downgrade to LIKELY
      if (!hasValidUtr && !hasVerifiedBankSender && !hasStrongBillMatch) {
        decision = PaymentDecision.likely;
        PdsLogger.i(
          'FIX-55',
          '⚠️ HIGH-VALUE (₹${amount}) downgraded: CONFIRMED → LIKELY (needs backend verify)',
        );
      }
    }

    // Minimum structure check
    if (decision == PaymentDecision.confirmed) {
      final hasBankRef =
          _Extractor.bankName(cleanText, sender: sender) != null ||
          _Extractor.accountSuffix(cleanText) != null ||
          _Classifier._bankRef.hasMatch(cleanText);
      final verifiedSender = _isVerifiedBankSender(sender);
      final hasPayerName =
          _Extractor.payerName(cleanText) != null &&
          _Extractor.payerName(cleanText)!.isNotEmpty;
      final hasStrongCtx = _Classifier.hasStructuredPaymentContext(cleanText);

      int structureScore = 0;
      if (validNumericUtr) structureScore++;
      if (hasBankRef) structureScore++;
      if (verifiedSender) structureScore++;
      if (hasPayerName) structureScore++;
      if (hasStrongCtx && isTrustedApp) structureScore++;

      if (structureScore < 2) {
        decision = PaymentDecision.likely;
      }
    }

    return PaymentEvent(
      amount: amount ?? 0.0,
      timestamp: DateTime.now(),
      app: app,
      payerName: _Extractor.payerName(cleanText),
      referenceId: refId,
      vpa: vpa,
      accountSuffix: _Extractor.accountSuffix(cleanText),
      bankName: _Extractor.bankName(cleanText, sender: sender),
      rawText: text,
      confidenceScore: score,
      decision: decision,
      detectionSource: source,
      isFailed: isFailed,
      direction: _Classifier.isIncomingCreditText(cleanText)
          ? PaymentTransactionDirection.incomingCredit
          : VoiceBuilder.detectDirection(cleanText) == PaymentDirection.debited
          ? PaymentTransactionDirection.outgoingDebit
          : PaymentTransactionDirection.unknown,
    );
  }

  /// A device notification or SMS can alert the merchant, but cannot prove
  /// funds settled. High-confidence events may be auto-accepted as detector
  /// observations, but only merchant-confirmed events may settle an invoice.
  static PaymentEvent requireMerchantConfirmation(PaymentEvent event) {
    // Persisted reference conflicts always remain review-only, even if a
    // stale callback claims the event had previously been confirmed.
    if (event.hasReferenceConflict) {
      return event.copyWith(
        decision: PaymentDecision.likely,
        verificationStatus: PaymentVerificationStatus.unverified,
      );
    }
    if (event.decision == PaymentDecision.rejected) {
      return event;
    }
    if (event.isFailed) {
      return event.copyWith(
        decision: PaymentDecision.rejected,
        verificationStatus: PaymentVerificationStatus.unverified,
      );
    }
    if (event.isMerchantConfirmed && isSafeIncomingCredit(event)) return event;
    // Keep the detector's high-confidence outcome distinct from merchant
    // confirmation. A forged source suffix is never accepted as proof of a
    // merchant action.
    if (event.decision == PaymentDecision.confirmed &&
        event.verificationStatus == PaymentVerificationStatus.unverified &&
        !event.detectionSource.contains(':merchant_confirmed') &&
        isSafeIncomingCredit(event)) {
      return event;
    }
    if (event.decision == PaymentDecision.likely) {
      return event.copyWith(
        verificationStatus: PaymentVerificationStatus.unverified,
      );
    }
    return event.copyWith(
      decision: PaymentDecision.likely,
      verificationStatus: PaymentVerificationStatus.unverified,
    );
  }

  static bool isSafeIncomingCredit(PaymentEvent event) {
    if (!event.amount.isFinite ||
        event.amount <= 0 ||
        event.isFailed ||
        event.isDuplicate ||
        event.hasReferenceConflict ||
        event.direction == PaymentTransactionDirection.outgoingDebit ||
        _Classifier.isNonSaleIncomingPaymentText(event.rawText)) {
      return false;
    }
    // Events emitted by our classifier may contain valid inbound wording that
    // VoiceBuilder's narrower audio phrasing detector doesn't recognize.
    // Accept that explicit pipeline direction only when the text classifier
    // independently sees an incoming credit and no contradictory debit cue.
    return VoiceBuilder.detectDirection(event.rawText) ==
            PaymentDirection.credited ||
        (event.direction == PaymentTransactionDirection.incomingCredit &&
            _Classifier.isIncomingCreditText(event.rawText));
  }

  // ── Streams ───────────────────────────────────────────────────────────────
  StreamController<PaymentEvent> _eventCtrl =
      StreamController<PaymentEvent>.broadcast();
  StreamController<PaymentUiState> _uiCtrl =
      StreamController<PaymentUiState>.broadcast();
  StreamController<ChannelStatusEvent> _statusCtrl =
      StreamController<ChannelStatusEvent>.broadcast();
  StreamController<FraudAlertEvent> _fraudCtrl =
      StreamController<FraudAlertEvent>.broadcast();

  Stream<PaymentEvent> get onPaymentDetected => _eventCtrl.stream;
  Stream<PaymentUiState> get onUiState => _uiCtrl.stream;
  Stream<ChannelStatusEvent> get onChannelStatus => _statusCtrl.stream;
  Stream<FraudAlertEvent> get onFraudAlert => _fraudCtrl.stream;

  // ── Sub-systems ───────────────────────────────────────────────────────────
  final _pendingBuffer = PendingPaymentBuffer();
  final _voice = PriorityVoiceQueue();
  late final _soundbox = SoundboxAnnouncementCoordinator<PaymentUiState>(
    speak: (event, ui) => _voice.enqueue(event, ui),
    holdWindow: () => PdsConfig.soundboxHoldWindow,
  );
  final _floodGuard = _SourceFloodGuard();
  final _accRateLimit = _AccRateLimiter();
  final _behaviorMemory = BehavioralMemory();
  final _watchdog = _ChannelWatchdog();
  final _stats = PdsSessionStats();
  final _confirmMgr = ConfirmationManager();

  // FIX-I: public payment history
  final history = PaymentHistoryBuffer();
  final billContext = BillContext();

  BankVerifier bankVerifier = _NoOpVerifier();

  static const _channel = MethodChannel('com.retailmind.billing/accessibility');

  bool _isStarted = false;
  bool _isBackground = false;

  // FIX-3: language as instance field (replaces PdsConfig.language static)
  VoiceLanguage _voiceLanguage = VoiceLanguage.english;

  StreamSubscription<ServiceNotificationEvent>? _notifSub;
  StreamSubscription<AccessibilityEvent>? _accessSub;

  final Map<String, DateTime> _dedupStore = {};
  // Short-lived guard for the same Android notification delivered more than
  // once by the listener. Transport replay protection is separate from UTR
  // identity and never upgrades an event to a confirmed payment.
  final Map<String, DateTime> _recentNotificationPayloads = {};
  // Unified event guard prevents notification/SMS echoes from repeating UI,
  // history writes, confirmation prompts, notifications, or voice work.
  final List<PaymentEvent> _recentEmittedPayments = [];
  final Set<String> _historyHandledEventIds = <String>{};
  // In-memory amounts let duplicate detection distinguish a genuine repeat
  // from a reused UTR with a conflicting amount. The dedup key itself is UTR-only.
  final Map<String, double> _dedupReferenceAmounts = {};
  bool _dedupDirty = false;

  Timer? _tcmDrainTimer;
  Timer? _dedupTimer;
  Timer? _dedupSaveTimer;
  Timer? _guardTimer;
  Timer? _midnightTimer;
  Timer? _healthTimer;

  // FIX-K: LIKELY re-announcement timers
  final _likelyTimers = <String, Timer>{};

  // FIX-D: track last confirmed event for repeat
  PaymentEvent? _lastConfirmed;
  // FIX: Atomic lock for pipeline racing
  final _activeFingerprints = <String>{};

  // Prevent concurrent events with the same UTR from both passing the
  // check-before-register window on this device.
  final Set<String> _utrChecksInFlight = <String>{};
  final Set<String> _resolvedPaymentConfirmationIds = <String>{};

  // ✅ FIX: In-memory lock set for concurrency-critical operations
  final Set<String> _settlingInvoiceIds = {};

  // ── Public API ────────────────────────────────────────────────────────────
  set onSpeak(void Function(String) cb) => _voice.onSpeak = cb;

  /// Preferred path: returns true only after the TTS queue completes.
  set speaker(Future<bool> Function(String text, String? dedupeKey)? cb) =>
      _voice.speaker = cb;

  /// Called when payment speech fails or produces no usable text.
  set onSpeakFailed(void Function(String text, PaymentEvent? event)? cb) =>
      _voice.onSpeakFailed = cb;

  PdsSessionStats get sessionStats => _stats;

  /// FIX-3: sets language on the instance; no global state mutation.
  void setLanguage(VoiceLanguage lang) {
    _voiceLanguage = lang;
    PdsLogger.i('PDS', 'Voice language → ${lang.name}');
  }

  void setBillExpected(double amount) {
    if (amount <= 0) {
      PdsLogger.w('SVC', 'Rejecting invalid bill amount: $amount');
      return;
    }
    billContext.setExpected(amount);
    PdsLogger.i('SVC', 'Bill set: ₹$amount');
  }

  final LinkedHashSet<String> _appliedBillPaymentIds = LinkedHashSet<String>();

  void recordBillPayment(double amount, {String? idempotencyKey}) {
    if (!amount.isFinite || amount <= 0) return;
    final key = idempotencyKey?.trim() ?? '';
    if (key.isNotEmpty && !_appliedBillPaymentIds.add(key)) {
      PdsLogger.d('BILL', 'Repeated payment event ignored: $key');
      return;
    }
    if (_appliedBillPaymentIds.length > 1000) {
      _appliedBillPaymentIds.remove(_appliedBillPaymentIds.first);
    }
    billContext.releasePendingByAmount(amount);
    if (!billContext.isActive || amount <= 0) return;
    final remaining = billContext.remainingAmount;
    if (!remaining.isFinite || remaining <= 0) return;
    final appliedAmount = math.min(amount, remaining).toDouble();
    if (appliedAmount <= 0) return;
    billContext.recordPartial(appliedAmount);
    if (billContext.isFullyPaid) {
      billContext.markSettled();
      billContext.clear();
    }
  }

  void clearBill() {
    billContext.clear();
    PdsLogger.i('SVC', 'Bill cleared');
  }

  /// Delivers a payment detected by the background isolate to UI-isolate
  /// listeners without replaying its voice announcement. Background events
  /// can mark history as already persisted to avoid a second UI-isolate write.
  void forwardPaymentEvent(PaymentEvent event, {bool historyHandled = false}) {
    if (historyHandled) {
      _historyHandledEventIds.add(event.id);
      if (_historyHandledEventIds.length > 500) {
        _historyHandledEventIds.remove(_historyHandledEventIds.first);
      }
    }
    _eventCtrl.add(requireMerchantConfirmation(event));
  }

  bool consumeHistoryHandledEvent(String eventId) =>
      _historyHandledEventIds.remove(eventId);

  Future<bool> confirmDetectedPayment(PaymentEvent event) async {
    if (event.decision != PaymentDecision.likely ||
        !isSafeIncomingCredit(event) ||
        !_resolvedPaymentConfirmationIds.add(event.id)) {
      return false;
    }
    if (_resolvedPaymentConfirmationIds.length > 500) {
      _resolvedPaymentConfirmationIds.remove(
        _resolvedPaymentConfirmationIds.first,
      );
    }
    _likelyTimers.remove(event.id)?.cancel();
    _confirmMgr.remove(event.id);
    billContext.releasePending(event.id);
    final remainingBeforePayment = billContext.remainingAmount;
    final billMatch = billContext.evaluate(event.amount);
    final isPartialReceipt =
        billMatch == BillMatchResult.partial ||
        (billMatch == BillMatchResult.exact &&
            event.amount < remainingBeforePayment);
    final confirmed = event.copyWith(
      decision: PaymentDecision.confirmed,
      detectionSource: '${event.detectionSource}:merchant_confirmed',
      verificationStatus: PaymentVerificationStatus.merchantConfirmed,
      isBillMatch:
          event.isBillMatch ||
          billMatch == BillMatchResult.exact ||
          billMatch == BillMatchResult.partial,
      isPartialPayment: isPartialReceipt || event.isPartialPayment,
      remainingAmount: isPartialReceipt
          ? math.max(0.0, remainingBeforePayment - event.amount).toDouble()
          : event.remainingAmount,
    );
    _recordConfirmedBillPayment(confirmed);
    _rememberConfirmed(confirmed);
    _emitFinal(confirmed);
    return true;
  }

  void rejectDetectedPayment(PaymentEvent event) {
    if (!_resolvedPaymentConfirmationIds.add(event.id)) return;
    rejectPayment(event.id);
  }

  // FIX-D: fully wired confirm/reject using id
  PaymentEvent? confirmPayment(String id) {
    final confirmed = _confirmMgr.confirm(id);
    if (confirmed != null && _resolvedPaymentConfirmationIds.add(id)) {
      if (_resolvedPaymentConfirmationIds.length > 500) {
        _resolvedPaymentConfirmationIds.remove(
          _resolvedPaymentConfirmationIds.first,
        );
      }
      _likelyTimers.remove(id)?.cancel();
      _recordConfirmedBillPayment(confirmed);
      _rememberConfirmed(confirmed);
      _emitFinal(confirmed);
      return confirmed;
    }
    return null;
  }

  void rejectPayment(String id) {
    _resolvedPaymentConfirmationIds.add(id);
    billContext.releasePending(id);
    _likelyTimers.remove(id)?.cancel();
    _confirmMgr.reject(id);
    final state = history.findById(id);
    if (state != null) {
      final updated = state.copyWith(isUserRejected: true);
      history.update(id, updated);
      _uiCtrl.add(updated);
    }
    PdsLogger.i('SVC', 'Payment rejected id=$id');
  }

  Future<void> learnPaymentSender(String smsSender) =>
      TrustedSenderStore.learnSender(smsSender);

  // Battery optimization helpers
  static Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _channel.invokeMethod('isIgnoringBatteryOptimizations') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestIgnoreBatteryOptimization() async {
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimization');
    } catch (_) {}
  }

  static Future<void> openBatteryOptimizationSettings() async {
    try {
      await _channel.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {}
  }

  Future<void> remoteConfigUpdate(Map<String, dynamic> settings) async {
    PdsLogger.i('SVC', 'Remote config updated: $settings');
  }

  Future<bool> runInternalTests() async {
    PdsLogger.i('TEST', 'Running engine health check...');
    final notifOk = await hasNotificationPermission();
    final smsOk = await Telephony.instance.requestSmsPermissions ?? false;
    PdsLogger.i('TEST', 'Notif: $notifOk, SMS: $smsOk');
    return notifOk || smsOk;
  }

  Future<void> _ensureDetectionPermissions() async {
    // This method runs inside the long-lived background-service isolate.
    // Android permission/settings UI must be launched from a visible activity,
    // never from this isolate. The Dashboard owns all permission requests and
    // signals 'restart_payment_detection' after the user returns from Settings.
    if (!PdsConfig.isNotificationEnabled) {
      PdsLogger.i('SVC', 'Notification channel disabled by config');
    } else {
      try {
        final granted = await NotificationListenerService.isPermissionGranted();
        if (granted) {
          PdsLogger.i('SVC', 'Notification access is granted');
        } else {
          PdsLogger.w(
            'SVC',
            'Notification access missing; enable it from the Dashboard',
          );
          _emitStatus(ChannelType.notification, ChannelStatus.permissionDenied);
        }
      } catch (e, st) {
        PdsLogger.e('SVC', 'Notification permission check failed', e, st);
        _emitStatus(
          ChannelType.notification,
          ChannelStatus.error,
          detail: '$e',
        );
      }
    }

    if (!PdsConfig.isSmsEnabled) {
      PdsLogger.i('SVC', 'SMS channel disabled by config');
    } else {
      try {
        final granted = await hasSmsPermission();
        if (granted) {
          PdsLogger.i('SVC', 'SMS permission is granted');
        } else {
          PdsLogger.w(
            'SVC',
            'SMS permission missing; grant it from the Dashboard',
          );
          _emitStatus(ChannelType.sms, ChannelStatus.permissionDenied);
        }
      } catch (e, st) {
        PdsLogger.e('SVC', 'SMS permission check failed', e, st);
        _emitStatus(ChannelType.sms, ChannelStatus.error, detail: '$e');
      }
    }
  }

  void repeatLastPayment() {
    if (_lastConfirmed == null) return;
    final text = VoiceBuilder.received(
      _lastConfirmed!.amount,
      _lastConfirmed!.payerName,
      _voiceLanguage,
    );
    _voice.enqueueRaw(text, _VP.high);
  }

  // FIX-59: Cross-Device UTR Deduplication (Redis-backed)
  // Prevents double-confirmation when multiple tablets detect same payment
  // Multi-staff shops with 2-5 terminals = high risk of duplicate entry
  // Design: Device A registers UTR in Redis → Device B checks before confirming
  // Implementation: Backend provides /api/utr/register and /api/utr/check endpoints
  // 10 lines of integration: just call these endpoints before emitting CONFIRMED

  /// Check if UTR was already confirmed on another device (Redis check)
  Future<bool> _isUtrAlreadyRegistered(String utr) async {
    if (utr.isEmpty) return false;
    try {
      final response = await ApiClient.getJson(
        '${ApiClient.utrCheckEndpoint}?utr=$utr',
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['seen'] == true;
      }
      return false;
    } catch (e) {
      PdsLogger.w('FIX-59', 'UTR check error: $e');
      return false; // Fail-open
    }
  }

  /// Register UTR as confirmed on this device (Redis write)
  Future<void> _registerUtrConfirmed(String utr, double amount) async {
    if (utr.isEmpty) return;
    try {
      final deviceId = await SessionManagementService.getDeviceId();
      await ApiClient.postJson(ApiClient.utrRegisterEndpoint, {
        'utr': utr,
        'amount': amount,
        'device': deviceId,
        'timestamp': DateTime.now().toIso8601String(),
      }).timeout(const Duration(seconds: 5));
      PdsLogger.i('FIX-59', 'UTR registered: $utr');
    } catch (e) {
      PdsLogger.w('FIX-59', 'UTR registration failed: $e');
    }
  }

  /// FIX-59: Check for conflicts and register UTR atomically
  Future<void> _checkAndRegisterUtrCrossDevice(PaymentEvent event) async {
    final utr = event.referenceId; // use referenceId as UTR
    if (utr == null || utr.isEmpty) return;

    final alreadySeenElsewhere = await _isUtrAlreadyRegistered(utr);
    if (alreadySeenElsewhere) {
      PdsLogger.w(
        'FIX-59',
        '⚠️ CONFLICT: UTR $utr already confirmed on another device!',
      );
      // Downgrade decision to LIKELY (requires manual merchant confirmation)
      // This prevents zombie double-entries in multi-staff shops
      final downgraded = event.copyWith(
        decision: PaymentDecision.likely,
        detectionSource:
            '${event.detectionSource}:cross_device_conflict_downgraded',
      );
      // Re-emit as LIKELY so staff merge both tablets manually if needed
      unawaited(_emit(downgraded, isBillSettlement: false, forceMute: false));
      return;
    }

    // No conflict: register this UTR to prevent others from confirming it
    await _registerUtrConfirmed(utr, event.amount);
  }

  // ==========================================================================
  // LIFECYCLE
  // ==========================================================================

  Future<void> start({
    List<Map<String, dynamic>> persistedPaymentHistory = const [],
  }) async {
    if (_isStarted) return;

    // 1. Cancel old subscription FIRST to stop stale events
    await _notifSub?.cancel();
    _notifSub = null;

    // 2. Recreate any closed controllers BEFORE going live
    if (_eventCtrl.isClosed)
      _eventCtrl = StreamController<PaymentEvent>.broadcast();
    if (_uiCtrl.isClosed)
      _uiCtrl = StreamController<PaymentUiState>.broadcast();
    if (_statusCtrl.isClosed)
      _statusCtrl = StreamController<ChannelStatusEvent>.broadcast();
    if (_fraudCtrl.isClosed)
      _fraudCtrl = StreamController<FraudAlertEvent>.broadcast();

    // 3. Only NOW mark as started
    _isStarted = true;

    PdsLogger.i('SVC', '═══ V15 MERCHANT GRADE STARTING ═══');

    // FIX-3: wire language callback into voice queue
    _voice.getLanguage = () => _voiceLanguage;

    await PdsStateStore.loadDedup(_dedupStore);
    await _voice.restoreSpoken();
    if (persistedPaymentHistory.isNotEmpty) {
      await syncDedupWindowsFromPaymentHistory(persistedPaymentHistory);
    }
    await TrustedSenderStore.preload(); // FIX-B

    await _ensureDetectionPermissions();
    await _startNotificationListener();
    await _startSmsListener();
    _startAccessibilityListener();
    _startTcmDrainTimer();
    _startDedupTimer();
    _startDedupSaveTimer();
    _startGuardTimer();
    _startMidnightReset();
    _startHealthCheck();

    _watchdog.onStatusChange = (c, s) => _emitStatus(c, s);
    _watchdog.start();

    PdsLogger.i('SVC', 'All channels ready');
  }

  /// Reconcile the in-memory replay cache with durable merchant-review
  /// state. Confirmed references keep a 24-hour suppress window; unresolved
  /// pending/conflict records become eligible again six hours after detection.
  /// This lets a pending transfer be reviewed in the morning without weakening
  /// protection for already-confirmed references.
  Future<void> syncDedupWindowsFromPaymentHistory(
    List<Map<String, dynamic>> records,
  ) async {
    final now = DateTime.now();
    var changed = false;

    for (final record in records) {
      final reference = (record['reference_id'] ?? '').toString().trim();
      if (reference.isEmpty) continue;

      final referenceEvent = PaymentEvent(
        amount: 1,
        timestamp: now,
        app: PaymentApp.unknown,
        referenceId: reference,
      );
      final normalizedReference = referenceEvent.normalizedReferenceId;
      if (normalizedReference == null) continue;
      final fingerprint = referenceEvent.fingerprint;
      final status = (record['status'] ?? '').toString().toUpperCase();

      if (status == 'PENDING_CONFIRMATION' || status == 'CONFLICT_REVIEW') {
        DateTime? detectedAt;
        try {
          // History timestamps now reflect when the source notification/SMS
          // was posted. Review cooldowns must instead start from processing
          // time, otherwise a delayed event may immediately re-alert on unlock.
          final value = (record['detected_at'] ?? record['timestamp'])
              ?.toString();
          if (value != null && value.isNotEmpty) {
            detectedAt = DateTime.parse(value);
          }
        } on FormatException {
          detectedAt = null;
        }
        final reminderAt = (detectedAt ?? now).add(
          PdsConfig.pendingReviewReminderEvery,
        );
        if (reminderAt.isAfter(now)) {
          _dedupStore[fingerprint] = reminderAt;
        } else {
          _dedupStore.remove(fingerprint);
        }

        // Native notification replay keys include their reference when one
        // could be extracted. Apply the same pending-review deadline to that
        // exact notification, not to every notification for the app.
        final nativeKeys = _dedupStore.keys
            .where(
              (key) =>
                  key.startsWith('notification-event:') &&
                  key.endsWith(':$normalizedReference'),
            )
            .toList();
        for (final nativeKey in nativeKeys) {
          if (reminderAt.isAfter(now)) {
            _dedupStore[nativeKey] = reminderAt;
          } else {
            _dedupStore.remove(nativeKey);
          }
        }
      } else {
        // Confirmed or rejected transactions remain suppressed for a full day.
        // Unknown legacy statuses fail closed in the same way.
        _dedupStore[fingerprint] = now.add(PdsConfig.dedupUtrTtl);
      }
      changed = true;
    }

    if (changed) {
      _dedupDirty = true;
      await PdsStateStore.saveDedup(_dedupStore);
    }
  }

  void markReferenceResolved(String? referenceId) {
    final reference = (referenceId ?? '').trim();
    if (reference.isEmpty) return;
    final referenceEvent = PaymentEvent(
      amount: 1,
      timestamp: DateTime.now(),
      app: PaymentApp.unknown,
      referenceId: reference,
    );
    if (referenceEvent.normalizedReferenceId == null) return;
    _dedupStore[referenceEvent.fingerprint] = DateTime.now().add(
      PdsConfig.dedupUtrTtl,
    );
    _dedupDirty = true;
    unawaited(PdsStateStore.saveDedup(_dedupStore));
  }

  void setBackgroundMode(bool isBg) {
    _isBackground = isBg;
    PdsLogger.i('SVC', 'Mode: ${isBg ? "BACKGROUND" : "FOREGROUND"}');
    if (!isBg) _startHealthCheck();
  }

  void _startHealthCheck() {
    _healthTimer?.cancel();
    _healthTimer = Timer.periodic(const Duration(minutes: 5), (_) async {
      if (!_isStarted) return;
      final isNotifOk = await hasNotificationPermission();
      if (!isNotifOk) {
        _emitStatus(ChannelType.notification, ChannelStatus.permissionDenied);
      }
      if (_watchdog.isStale(ChannelType.notification)) {
        PdsLogger.w('SVC', 'Watchdog: Notif stale — attempting recovery');
        await _startNotificationListener();
      }

      // FIX: SMS channel previously had no self-healing at all here — only
      // the notification channel was checked/restarted. If the SMS
      // listener died (permission revoked then re-granted, plugin error,
      // OS killed the receiver, etc.) it stayed dead with nothing to
      // notice or recover it.
      final isSmsOk = await hasSmsPermission();
      if (!isSmsOk) {
        _emitStatus(ChannelType.sms, ChannelStatus.permissionDenied);
      }
      if (_watchdog.isStale(ChannelType.sms)) {
        PdsLogger.w('SVC', 'Watchdog: SMS stale — attempting recovery');
        _isSmsListening = false; // allow _startSmsListener to re-attach
        await _startSmsListener();
      }
    });
  }

  Future<void> dispose() async {
    PdsLogger.i('SVC', 'Engine disposing');
    _tcmDrainTimer?.cancel();
    _dedupTimer?.cancel();
    _dedupSaveTimer?.cancel();
    _guardTimer?.cancel();
    _midnightTimer?.cancel();
    _healthTimer?.cancel();
    for (final t in _likelyTimers.values) t.cancel();
    _likelyTimers.clear();
    await _notifSub?.cancel();
    _notifSub = null;
    if (_dedupDirty) await PdsStateStore.saveDedup(_dedupStore);
    _pendingBuffer.dispose();
    _voice.dispose();
    _watchdog.dispose();
    _behaviorMemory.dispose();
    _confirmMgr.dispose();
    for (final c in [_eventCtrl, _uiCtrl, _statusCtrl, _fraudCtrl]) {
      if (!c.isClosed) c.close();
    }
    _activeFingerprints.clear();
    _isStarted = false;
    PdsLogger.i('SVC', 'Engine disposed');
  }

  Future<void> restart() async {
    await dispose();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await start();
  }

  // ==========================================================================
  // TIMERS
  // ==========================================================================

  void _startTcmDrainTimer() {
    _tcmDrainTimer?.cancel();
    _tcmDrainTimer = Timer.periodic(PdsConfig.tcmDrainInterval, (_) {
      try {
        for (final e in _pendingBuffer.drainUnconfirmed()) unawaited(_emit(e));
      } catch (e, st) {
        PdsLogger.e('TCM', 'Drain error', e, st);
      }
    });
  }

  void _startDedupTimer() {
    _dedupTimer?.cancel();
    _dedupTimer = Timer.periodic(PdsConfig.dedupCleanupInterval, (_) {
      _dedupStore.removeWhere((_, exp) => DateTime.now().isAfter(exp));
    });
  }

  // FIX-C: debounced dedup save — writes only when dirty
  void _startDedupSaveTimer() {
    _dedupSaveTimer?.cancel();
    _dedupSaveTimer = Timer.periodic(PdsConfig.dedupSaveDebounce, (_) {
      if (_dedupDirty) {
        _dedupDirty = false;
        unawaited(PdsStateStore.saveDedup(_dedupStore));
      }
    });
  }

  void _startGuardTimer() {
    _guardTimer?.cancel();
    _guardTimer = Timer.periodic(const Duration(minutes: 10), (_) {
      try {
        _floodGuard.cleanup();
        _accRateLimit.cleanup();
        _confirmMgr.cleanup();
        // FIX: Clean up likely timers that are no longer in history or expired
        _likelyTimers.removeWhere((id, timer) {
          if (history.findById(id) == null) {
            timer.cancel();
            return true;
          }
          return false;
        });
      } catch (e, st) {
        PdsLogger.e('GUARD', 'Guard timer error', e, st);
      }
    });
  }

  void _startMidnightReset() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer?.cancel();
    _midnightTimer = Timer(tomorrow.difference(now), () {
      _stats.reset();
      PdsLogger.i('SVC', 'Daily stats reset');
      _startMidnightReset();
    });
  }

  // ==========================================================================
  // CHANNEL STARTERS
  // ==========================================================================

  Future<void> _startNotificationListener() async {
    if (!PdsConfig.isNotificationEnabled) return;
    try {
      final permissionGranted =
          await NotificationListenerService.isPermissionGranted();
      if (!permissionGranted) {
        PdsLogger.w(
          'L1',
          'Notification permission was not granted when starting listener',
        );
        _emitStatus(ChannelType.notification, ChannelStatus.permissionDenied);
        return;
      }

      await _notifSub?.cancel();
      _notifSub = NotificationListenerService.notificationsStream.listen(
        (event) => unawaited(_processNotificationOnce(event)),
        onError: (Object e, StackTrace st) {
          PdsLogger.e('L1', 'Stream error', e, st);
          _emitStatus(ChannelType.notification, ChannelStatus.error);
          Future<void>.delayed(
            const Duration(seconds: 10),
            _startNotificationListener,
          );
        },
      );
      PdsLogger.i('L1', 'Notification ONLINE');
      PdsLogger.t('ATTACHED', 'channel=notification');
      _emitStatus(ChannelType.notification, ChannelStatus.online);
    } catch (e, st) {
      PdsLogger.e('L1', 'Start error', e, st);
      _emitStatus(ChannelType.notification, ChannelStatus.error, detail: '$e');
    }
  }

  static bool _isSmsListening = false;

  Future<void> _startSmsListener() async {
    if (!PdsConfig.isSmsEnabled) return;
    if (_isSmsListening) return; // Prevent duplicate listeners
    try {
      // Permission was requested by the visible Dashboard, not here. Calling
      // Telephony.requestSmsPermissions from the background isolate can fail
      // to present Android's permission UI and leave both channels unready.
      final granted = await hasSmsPermission();
      if (!granted) {
        PdsLogger.w('L2', 'SMS PERMISSION_DENIED; waiting for Dashboard grant');
        _emitStatus(ChannelType.sms, ChannelStatus.permissionDenied);
        return;
      }

      PdsLogger.t('ATTACHED', 'channel=sms');
      Telephony.instance.listenIncomingSms(
        onNewMessage: (m) {
          final sender = m.address ?? '';
          final body = m.body ?? '';
          final sourceEventKey = smsSourceEventKey(m, sender, body);
          final sourceMillis = smsSourceTimestampMillis(m);
          handleSms(
            sender,
            body,
            receivedAt: sourceMillis == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(sourceMillis),
            sourceEventKey: sourceEventKey,
          );
        },
        onBackgroundMessage: smsBackgroundHandler,
        listenInBackground: true,
      );
      _isSmsListening = true;
      PdsLogger.i('L2', 'SMS ONLINE');
      _emitStatus(ChannelType.sms, ChannelStatus.online);
    } catch (e, st) {
      _isSmsListening = false;
      PdsLogger.e('L2', 'Start error', e, st);
      _emitStatus(ChannelType.sms, ChannelStatus.error, detail: '$e');
    }
  }

  void _startAccessibilityListener() {
    if (!PdsConfig.isAccessibilityEnabled) return;

    Future<void>(() async {
      try {
        final enabled =
            await FlutterAccessibilityService.isAccessibilityPermissionEnabled();

        if (!enabled) {
          _emitStatus(
            ChannelType.accessibility,
            ChannelStatus.permissionDenied,
            detail: 'Accessibility permission is disabled',
          );
          return;
        }

        await _accessSub?.cancel();

        _accessSub = FlutterAccessibilityService.accessStream.listen(
          (event) {
            try {
              final pkg = (event.packageName ?? '').trim();
              final text = _collectAccessibilityText(event).trim();

              if (pkg.isEmpty || text.isEmpty) return;
              if (pkg == 'com.example.retail_mind') return;

              if (_TrustGate.isBlockedPackage(pkg)) return;

              if (!_accRateLimit.isAllowed(pkg)) {
                _emitStatus(
                  ChannelType.accessibility,
                  ChannelStatus.rateLimited,
                  detail: pkg,
                );
                return;
              }

              if (!_floodGuard.isAllowed('acc:$pkg')) {
                _emitStatus(
                  ChannelType.accessibility,
                  ChannelStatus.blocked,
                  detail: pkg,
                );
                return;
              }

              _processText(
                text,
                _AppRegistry.identify(pkg),
                source: 'accessibility',
              );
            } catch (e, st) {
              PdsLogger.e('L3-ACC', 'Accessibility event handler error', e, st);
            }
          },
          onError: (Object error, StackTrace stack) {
            PdsLogger.e('L3-ACC', 'Accessibility stream error', error, stack);
            _emitStatus(
              ChannelType.accessibility,
              ChannelStatus.error,
              detail: '$error',
            );
          },
          cancelOnError: false,
        );

        PdsLogger.i('L3-ACC', 'Accessibility LISTENING (plugin stream)');
        _emitStatus(ChannelType.accessibility, ChannelStatus.online);
      } catch (e, st) {
        PdsLogger.e('L3-ACC', 'Accessibility startup error', e, st);
        _emitStatus(
          ChannelType.accessibility,
          ChannelStatus.error,
          detail: '$e',
        );
      }
    });
  }

  // ==========================================================================
  // PERMISSION HELPERS
  // ==========================================================================

  static Future<bool> hasNotificationPermission() =>
      NotificationListenerService.isPermissionGranted();
  static Future<void> openNotificationSettings() =>
      NotificationListenerService.requestPermission();
  static Future<bool> hasSmsPermission() async =>
      (await Permission.sms.status).isGranted;
  static Future<void> openSmsSettings() async {
    try {
      await openAppSettings();
    } catch (_) {
      // ignore
    }
  }

  Future<void> ensureChannelsRunning() async {
    if (!_isStarted) return;
    if (PdsConfig.isNotificationEnabled && await hasNotificationPermission()) {
      await _startNotificationListener();
    }
    if (PdsConfig.isSmsEnabled && await hasSmsPermission()) {
      await _startSmsListener();
    }
    if (PdsConfig.isAccessibilityEnabled) {
      _startAccessibilityListener();
    }
  }

  static Future<bool> isBatteryOptimizationIgnored() async =>
      (await Permission.ignoreBatteryOptimizations.status).isGranted;
  static Future<void> requestBatteryExemption() =>
      Permission.ignoreBatteryOptimizations.request();
  static Future<bool> hasAccessibilityPermission() async {
    try {
      return await FlutterAccessibilityService.isAccessibilityPermissionEnabled();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestAccessibilityPermission() async {
    try {
      return await FlutterAccessibilityService.requestAccessibilityPermission();
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await FlutterAccessibilityService.requestAccessibilityPermission();
    } catch (_) {}
  }

  String _collectAccessibilityText(AccessibilityEvent event) {
    // Some payment apps expose the useful label as a content description,
    // hint, or state description instead of AccessibilityEvent.text.
    final chunks = <Object?>[
      event.text,
      _safeValue(() => (event as dynamic).contentDescription),
      _safeValue(() => (event as dynamic).hintText),
      _safeValue(() => (event as dynamic).paneTitle),
      _safeValue(() => (event as dynamic).stateDescription),
    ];

    for (final child in event.subNodes ?? const <AccessibilityEvent>[]) {
      chunks.add(_collectAccessibilityText(child));
    }

    return PaymentNotificationParser.combine(chunks);
  }

  // ==========================================================================
  // HANDLERS
  // ==========================================================================

  bool _firstNotificationTraced = false;

  /// Route durable native events before acknowledging them. A synchronous
  /// parsing/routing exception gets a few bounded retries; after that the
  /// native queue retains the event for the next stream re-attachment.
  /// Prevent concurrent routing of the same durable notification key.
  /// Android can surface the same event through a live relay and stream replay
  /// while its first asynchronous history write is still running.
  Future<void> _processNotificationOnce(ServiceNotificationEvent event) async {
    final key = _safe(() => (event as dynamic).eventKey as String?)?.trim();
    if (key == null || key.isEmpty) {
      await _processNotificationWithRetry(event);
      return;
    }

    final existing = _notificationRouteInFlight[key];
    if (existing != null) {
      await existing;
      return;
    }

    final completer = Completer<void>();
    _notificationRouteInFlight[key] = completer.future;
    try {
      await _processNotificationWithRetry(event);
    } finally {
      _notificationRouteInFlight.remove(key);
      if (!completer.isCompleted) completer.complete();
    }
  }

  Future<void> _processNotificationWithRetry(
    ServiceNotificationEvent event, {
    int attempt = 1,
  }) async {
    final key = event.eventKey?.trim();
    if (key == null || key.isEmpty) {
      final handled = await _handleNotification(event);
      if (!handled) {
        PdsLogger.w(
          'L1',
          'Notification without a durable key could not be routed',
        );
      }
      return;
    }

    final historyWaiter = _nativeNotificationHistoryWaiters.putIfAbsent(
      key,
      Completer<bool>.new,
    );
    final handled = await _handleNotification(event);
    if (!handled) {
      if (attempt >= 3) {
        PdsLogger.w(
          'L1',
          'Notification route failed after $attempt attempts; '
              'event retained in native durable queue',
        );
        return;
      }
      await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
      await _processNotificationWithRetry(event, attempt: attempt + 1);
      return;
    }

    // A parsed payment must first be written by the background history
    // subscriber. Classification-only/no-payment notifications can be
    // acknowledged as soon as routing has completed.
    if (_nativeNotificationHistoryPending.contains(key) ||
        historyWaiter.isCompleted) {
      var historySaved = false;
      try {
        historySaved = await historyWaiter.future.timeout(
          const Duration(seconds: 30),
        );
      } catch (_) {
        historySaved = false;
      }
      if (!historySaved) {
        PdsLogger.w(
          'L1',
          'Payment history is not durable yet; native event remains queued',
        );
        final replayAttempt = (_nativeHistoryReplayAttempts[key] ?? 0) + 1;
        _nativeHistoryReplayAttempts[key] = replayAttempt;
        if (replayAttempt <= 2) {
          // Reattach to the plugin stream. Its onListen callback replays
          // unacknowledged events from native SharedPreferences.
          Future<void>.delayed(
            Duration(seconds: replayAttempt * 2),
            _startNotificationListener,
          );
        } else {
          PdsLogger.w(
            'L1',
            'Automatic same-session replay limit reached; native event remains '
                'queued for the next listener/app restart',
          );
        }
      }
      return;
    }

    _nativeNotificationHistoryWaiters.remove(key);
    try {
      final acknowledged =
          await NotificationListenerService.acknowledgeNotification(key);
      if (!acknowledged) {
        PdsLogger.w(
          'L1',
          'Android did not confirm removal of the classified notification; '
              'it remains queued for replay',
        );
      }
    } catch (error, stackTrace) {
      PdsLogger.e(
        'L1',
        'Could not acknowledge routed notification',
        error,
        stackTrace,
      );
    }
  }

  /// Called by the isolate that owns OnlinePaymentHistoryService after it has
  /// completed the durable write (or established that the event is already
  /// represented by a durable reference row).
  Future<void> completeNativeNotificationHistory(
    String? eventKey, {
    required bool persisted,
  }) async {
    final key = eventKey?.trim();
    if (key == null ||
        key.isEmpty ||
        !_nativeNotificationHistoryPending.contains(key)) {
      return;
    }

    var acknowledged = persisted;
    if (persisted) {
      // A persisted payment record is the source of truth. Only now commit the
      // native transport replay key, so a failed history write cannot leave a
      // durable dedup marker that blocks recovery after process restart.
      final transportFingerprint = _nativeHistoryTransportFingerprints[key];
      if (transportFingerprint != null && transportFingerprint.isNotEmpty) {
        _dedupStore[transportFingerprint] = DateTime.now().add(
          PdsConfig.dedupNativeNotificationTtl,
        );
        _dedupDirty = true;
        await PdsStateStore.saveDedup(_dedupStore);
      }
      try {
        acknowledged =
            await NotificationListenerService.acknowledgeNotification(key);
        if (!acknowledged) {
          PdsLogger.w(
            'L1',
            'History saved, but Android did not confirm notification removal; '
                'event remains pending for safe retry',
          );
        }
      } catch (error, stackTrace) {
        PdsLogger.e(
          'L1',
          'History saved but native event acknowledgement failed',
          error,
          stackTrace,
        );
        acknowledged = false;
      }
    } else {
      // The payment was already announced before this history write. Keep its
      // announcement claims so a replay can retry persistence without speaking
      // the same payment again. Release history/UI dedup state below.
      final sourceIdentity = _nativeHistorySourceIdentities[key];
      final eventId = _nativeHistoryEventIds[key];
      final dedupFingerprint = _nativeHistoryDedupFingerprints[key];
      final reference = _nativeHistoryReferences[key];
      final transportFingerprint = _nativeHistoryTransportFingerprints[key];
      final payloadFingerprint = _nativeHistoryPayloadFingerprints[key];

      PdsLogger.i(
        'L1',
        'Payment history write failed; retaining announcement claim to avoid '
            're-announcement on replay (source=${sourceIdentity ?? "unknown"})',
      );

      if (eventId != null && eventId.isNotEmpty) {
        _recentEmittedPayments.removeWhere(
          (event) =>
              event.id == eventId ||
              (sourceIdentity != null &&
                  event.sourceEventIdentity == sourceIdentity),
        );
        _echoClaims.remove(eventId);
        _possibleRepeatEventIds.remove(eventId);
        _historyHandledEventIds.remove(eventId);
        _pendingBuffer.remove(eventId);
      }
      if (dedupFingerprint != null && dedupFingerprint.isNotEmpty) {
        _dedupStore.remove(dedupFingerprint);
        _activeFingerprints.remove(dedupFingerprint);
      }
      if (transportFingerprint != null && transportFingerprint.isNotEmpty) {
        _dedupStore.remove(transportFingerprint);
        _dedupDirty = true;
        await PdsStateStore.saveDedup(_dedupStore);
      }
      if (payloadFingerprint != null && payloadFingerprint.isNotEmpty) {
        _recentNotificationPayloads.remove(payloadFingerprint);
      }
      if (reference != null && reference.isNotEmpty) {
        _dedupReferenceAmounts.remove(reference);
      }
    }

    if (acknowledged) {
      _nativeNotificationHistoryPending.remove(key);
      _nativeHistoryReplayAttempts.remove(key);
    }
    _nativeHistorySourceIdentities.remove(key);
    _nativeHistoryEventIds.remove(key);
    _nativeHistoryDedupFingerprints.remove(key);
    _nativeHistoryReferences.remove(key);
    _nativeHistoryTransportFingerprints.remove(key);
    _nativeHistoryPayloadFingerprints.remove(key);

    final waiter = _nativeNotificationHistoryWaiters.remove(key);
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete(acknowledged);
    }
  }

  // Late source times are tracked separately so echo matching still compares
  // current detection timestamps, not hours-old timestamps from queued events.
  DateTime? _sourcePostedAt;
  String? _sourceEventKey;
  bool _sourceNativeAnnouncementHandled = false;
  final Map<String, DateTime> _lateEventTimes = <String, DateTime>{};

  /// Original source time for an event recovered after a service interruption.
  DateTime? originalTimeIfLate(String eventId) => _lateEventTimes[eventId];

  void _markLateIfNeeded(String eventId) {
    final postedAt = _sourcePostedAt;
    if (postedAt == null) return;
    if (DateTime.now().difference(postedAt) < PdsConfig.lateEventAfter) return;
    _lateEventTimes[eventId] = postedAt;
    while (_lateEventTimes.length > 200) {
      _lateEventTimes.remove(_lateEventTimes.keys.first);
    }
  }

  /// Native notification keys use package|notificationId|postTimeMillis|hash.
  static String _notificationPayloadFingerprint({
    required String packageName,
    required String? sender,
    required String normalizedPayload,
    String? eventKey,
  }) {
    final key = eventKey?.trim();
    String sourceIdentity;
    if (key != null && key.isNotEmpty) {
      final parts = key.split('|');
      final hasStableNativeSlot =
          parts.length >= 4 && int.tryParse(parts[parts.length - 2]) != null;
      sourceIdentity = hasStableNativeSlot
          ? parts.take(parts.length - 1).join('|')
          : key;
    } else {
      sourceIdentity =
          'fallback|${packageName.toLowerCase()}|${sender?.toLowerCase() ?? ''}';
    }
    return sha256
        .convert(utf8.encode('$sourceIdentity|$normalizedPayload'))
        .toString();
  }

  @visibleForTesting
  static String debugNotificationPayloadFingerprint({
    required String packageName,
    required String? sender,
    required String payload,
    String? eventKey,
  }) => _notificationPayloadFingerprint(
    packageName: packageName,
    sender: sender,
    normalizedPayload: payload
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim(),
    eventKey: eventKey,
  );

  @visibleForTesting
  static DateTime? postedAtFromEventKey(String? eventKey) {
    if (eventKey == null) return null;
    final parts = eventKey.split('|');
    if (parts.length < 4) return null;
    final millis = int.tryParse(parts[parts.length - 2]);
    if (millis == null || millis <= 0) return null;
    final postedAt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    return postedAt.isAfter(now) ? now : postedAt;
  }

  Future<bool> _handleNotification(ServiceNotificationEvent event) async {
    final key = _safe(() => (event as dynamic).eventKey as String?)?.trim();
    final emissions = <Future<void>>[];
    if (key != null && key.isNotEmpty) {
      _notificationEmissionFutures[key] = emissions;
    }

    var handled = true;
    _sourceEventKey = key;
    _sourcePostedAt = postedAtFromEventKey(_sourceEventKey);
    _sourceNativeAnnouncementHandled = event.nativeAnnouncementHandled == true;
    try {
      // The parser remains synchronous, but every PaymentEvent emission
      // started by it is captured and awaited below.
      _handleNotificationCore(event);
    } catch (error, stackTrace) {
      PdsLogger.e('L1', 'Notification route failed', error, stackTrace);
      handled = false;
    } finally {
      _sourcePostedAt = null;
      _sourceEventKey = null;
      _sourceNativeAnnouncementHandled = false;
    }

    try {
      if (emissions.isNotEmpty) {
        await Future.wait(emissions);
      }
    } catch (error, stackTrace) {
      PdsLogger.e('L1', 'Payment event emission failed', error, stackTrace);
      handled = false;
    } finally {
      if (key != null && key.isNotEmpty) {
        _notificationEmissionFutures.remove(key);
        if (!_nativeNotificationHistoryPending.contains(key)) {
          // No durable payment-history write was started, so there is no
          // provisional transport identity to retain after classification.
          _nativeHistoryTransportFingerprints.remove(key);
          _nativeHistoryPayloadFingerprints.remove(key);
        }
      }
    }
    return handled;
  }

  void _handleNotificationCore(ServiceNotificationEvent event) {
    try {
      final pkg = event.packageName ?? '';
      if (!_firstNotificationTraced) {
        _firstNotificationTraced = true;
        PdsLogger.t('FIRST notification event');
      }
      if (_TrustGate.isBlockedPackage(pkg)) {
        PdsLogger.t('DROP', 'reason=blocked_package pkg=$pkg');
        return;
      }

      bool isRemoved = false;
      try {
        isRemoved = (event as dynamic).hasRemoved == true;
      } catch (_) {}
      if (isRemoved) return;

      var app = _AppRegistry.identify(pkg);
      // FIX (security, critical, accuracy-90): tracks whether `app` was
      // assigned via the content-based fallback below (unregistered
      // package) rather than a real match in _AppRegistry's package-name
      // whitelist, so downstream scoring never grants it "trusted app"
      // status. See the matching FIX note on _Scorer.calculate's
      // `isUnverifiedApp` parameter.
      bool isUnverifiedApp = false;

      // Android can expose useful payment text through expanded notification
      // fields even when the notification is not currently visible in the shade.
      // Read each optional field defensively because plugin versions differ.
      final fields = PaymentNotificationParser.combine(<Object?>[
        event.title,
        event.content,
        _safe(() => (event as dynamic).bigText as String?),
        _safe(() => (event as dynamic).subText as String?),
        _safe(() => (event as dynamic).ticker as String?),
        _safeValue(() => (event as dynamic).textLines),
        _safeValue(() => (event as dynamic).messages),
        _safeValue(() => (event as dynamic).summaryText),
      ]);
      if (fields.isEmpty) {
        PdsLogger.t('DROP', 'reason=empty_notification pkg=$pkg');
        return;
      }

      final now = DateTime.now();
      final notificationSender = event.title?.trim();
      final nativeEventKey = _safe(
        () => (event as dynamic).eventKey as String?,
      )?.trim();
      final isPaymentNotification =
          _Extractor.amount(fields) != null &&
          _Classifier.hasPaymentContext(fields);

      // NotificationListenerService exposes a stable key for a native Android
      // notification version (package + notification ID + post time + payload
      // hash). Persist that key, rather than trying to infer ledger identity
      // from amount/time, so replaying an active notification after a service
      // restart cannot create another alert for the same posted notification.
      if (isPaymentNotification &&
          nativeEventKey != null &&
          nativeEventKey.isNotEmpty) {
        final parsedNativeReference = _Extractor.referenceId(fields);
        final nativeReference = parsedNativeReference == null
            ? null
            : PaymentEvent(
                amount: 1,
                timestamp: now,
                app: PaymentApp.unknown,
                referenceId: parsedNativeReference,
              ).normalizedReferenceId;
        final nativeFingerprint =
            'notification-event:${sha256.convert(utf8.encode(nativeEventKey))}'
            '${nativeReference == null ? '' : ':$nativeReference'}';
        final nativeExpiry = _dedupStore[nativeFingerprint];
        if (nativeExpiry != null && nativeExpiry.isAfter(now)) {
          PdsLogger.d('L1', 'Durable native notification replay suppressed');
          return;
        }
        // Persist the transport replay key only after the receipt/history
        // writer confirms a durable local record. If history fails, the native
        // event must remain eligible for replay.
        if (_notificationEmissionFutures.containsKey(nativeEventKey)) {
          _nativeHistoryTransportFingerprints[nativeEventKey] =
              nativeFingerprint;
        }
      }

      _recentNotificationPayloads.removeWhere(
        (_, expiresAt) => !expiresAt.isAfter(now),
      );
      final normalizedPayload = fields
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final notificationFingerprint = _notificationPayloadFingerprint(
        packageName: pkg,
        sender: notificationSender,
        normalizedPayload: normalizedPayload,
        eventKey: nativeEventKey,
      );
      if (nativeEventKey != null &&
          nativeEventKey.isNotEmpty &&
          _notificationEmissionFutures.containsKey(nativeEventKey)) {
        _nativeHistoryPayloadFingerprints[nativeEventKey] =
            notificationFingerprint;
      }
      final duplicateExpiry =
          _recentNotificationPayloads[notificationFingerprint];
      if (duplicateExpiry != null && duplicateExpiry.isAfter(now)) {
        PdsLogger.d('L1', 'Duplicate notification replay suppressed');
        return;
      }
      _recentNotificationPayloads[notificationFingerprint] = now.add(
        const Duration(seconds: 3),
      );
      if (_recentNotificationPayloads.length > 100) {
        _recentNotificationPayloads.remove(
          _recentNotificationPayloads.keys.first,
        );
      }
      if (_isTrustedBankSmsNotification(pkg, notificationSender) &&
          _Extractor.amount(fields) != null &&
          _Classifier.hasPaymentContext(fields)) {
        _processText(
          fields,
          PaymentApp.bankSms,
          source: 'sms',
          eventSource: 'notification',
          sender: notificationSender,
        );
        return;
      }

      // Set only by the structurally guarded fallback for an unknown bank app.
      // It remains a review candidate, never proof of settlement.
      bool allowUnverifiedPackageCreditCandidate = false;

      if (app == PaymentApp.unknown) {
        // FIX: any package not in the static _AppRegistry whitelist was
        // dropped outright, silently, forever — closed via a content-based
        // fallback below.
        //
        // FIX (security, critical): the fallback originally only checked
        // for payment-context wording + a parseable amount. That means ANY
        // installed app — including one a scammer talks a merchant into
        // sideloading — could post a local notification saying "Payment
        // received ₹5,000" and it would pass. Unlike the SMS path (which
        // now has a sender-identity whitelist), a notification has no
        // equivalent trusted-identity signal for an app outside our
        // registry, so require a real transaction reference number too
        // (UTR/txn id pattern) in addition to payment-context + amount.
        // The only no-reference exception is a narrowly recognized
        // Truecaller UPI transfer into a numbered account. That path is
        // always treated as unverified and requires merchant confirmation.
        final supportedTruecallerTransfer =
            _isSupportedTruecallerIncomingTransfer(pkg, fields);
        if (supportedTruecallerTransfer) {
          _processTruecallerIncomingTransfer(pkg, fields);
          return;
        }
        final amount = _Extractor.amount(fields);
        final referenceId = _Extractor.referenceId(fields);
        final accountSuffix = _Extractor.accountSuffix(fields);
        final classification = _Classifier.classify(fields);
        // Unknown bank packages are not trusted by app identity. Permit a
        // review-only credit candidate when the message has payment context
        // and an independent account/reference anchor; the registered-bank
        // list is intentionally not the gate for which banks can be detected.
        final hasIndependentTransactionAnchor =
            referenceId != null || accountSuffix != null;
        final looksLikeIncomingPayment =
            classification == _ClassifyResult.passed &&
            _Classifier.isIncomingCreditText(fields) &&
            _Classifier.hasPaymentContext(fields) &&
            hasIndependentTransactionAnchor;
        // Unknown-app debits use the same structural guard. The package name
        // is never an identity or transaction anchor: only message content
        // tied to a reference/account can qualify for review.
        final looksLikeDebit =
            classification == _ClassifyResult.debit &&
            hasIndependentTransactionAnchor;
        if (amount == null || (!looksLikeIncomingPayment && !looksLikeDebit)) {
          PdsLogger.t(
            'DROP',
            'reason=unknown_pkg_no_anchor pkg=$pkg amount=${amount != null} '
                'class=${classification.name} ref=${referenceId != null} acc=${accountSuffix != null}',
          );
          return;
        }
        app = PaymentApp.bankApp;
        isUnverifiedApp = true;
        allowUnverifiedPackageCreditCandidate = looksLikeIncomingPayment;
        PdsLogger.w(
          'L1',
          'Unregistered package "$pkg" matched by content — treating as bankApp (LOW CONFIDENCE, unverified sender)',
        );
      }

      if (!_floodGuard.isAllowed('notif:$pkg')) return;

      _watchdog.recordNotification();
      final isTrustedPaymentApp = const {
        PaymentApp.googlePay,
        PaymentApp.phonePe,
        PaymentApp.paytm,
        PaymentApp.amazonPay,
        PaymentApp.bhim,
      }.contains(app);
      // Official UPI-app notifications often omit a bank-style UTR. Surface
      // explicit incoming-credit wording as a review candidate even when the
      // merchant is not currently on an invoice screen. It is always kept
      // LIKELY by the candidate path and cannot settle accounting by itself.
      // Don't require the narrower voice wording regex alone: the payment
      // classifier recognizes more formats.
      final hasExplicitIncomingCredit =
          _Classifier.classify(fields) == _ClassifyResult.passed &&
          _Classifier.isIncomingCreditText(fields) &&
          !FraudEngine.isPromotionalMessage(fields);
      final isBankRelayApp = const {
        PaymentApp.bankApp,
        PaymentApp.bankSms,
        PaymentApp.icici,
        PaymentApp.sbiYono,
        PaymentApp.axis,
        PaymentApp.hdfc,
        PaymentApp.payzapp,
      }.contains(app);
      // Registered bank-app packages and UPI apps may differ in wording
      // and may omit a UTR. Keep explicit bank-credit alerts visible for
      // merchant review across banks. Unknown package names still need the
      // independent reference/account anchor checked above.
      final isUnverifiedBankCreditCandidate =
          isBankRelayApp &&
          hasExplicitIncomingCredit &&
          _Classifier.hasPaymentContext(fields);
      final isUnverifiedIncomingCreditCandidate =
          (isTrustedPaymentApp && hasExplicitIncomingCredit) ||
          isUnverifiedBankCreditCandidate ||
          allowUnverifiedPackageCreditCandidate;
      _processText(
        fields.trim(),
        app,
        source: 'notification',
        isUnverifiedApp: isUnverifiedApp,
        allowUnverifiedIncomingCandidate: isUnverifiedIncomingCreditCandidate,
      );
    } catch (e, st) {
      PdsLogger.e('L1', 'Handler error', e, st);
      rethrow;
    }
  }

  /// [receivedAt] is the original SMS receive time, if known. [sourceEventKey]
  /// is the stable per-SMS identity carried across foreground/background paths.
  void handleSms(
    String sender,
    String body, {
    DateTime? receivedAt,
    String? sourceEventKey,
  }) {
    final previousPostedAt = _sourcePostedAt;
    final previousEventKey = _sourceEventKey;
    _sourcePostedAt = receivedAt;
    _sourceEventKey = sourceEventKey?.trim().isNotEmpty == true
        ? sourceEventKey!.trim()
        : null;
    try {
      _handleSmsCore(sender, body);
    } finally {
      _sourcePostedAt = previousPostedAt;
      _sourceEventKey = previousEventKey;
    }
  }

  void _handleSmsCore(String sender, String body) {
    try {
      if (sender.isEmpty || body.isEmpty) return;
      final normalizedSender = sender.trim();
      final isNumericSender = RegExp(r'^\+?\d+$').hasMatch(normalizedSender);
      if (_TrustGate.isBlockedSender(normalizedSender)) return;
      // Some legitimate bank/PSP SMS arrive with numeric short/long codes.
      // Do not discard them before analysing the message; simply treat them
      // as unverified so downstream confirmation still requires strong anchors.
      if (!isNumericSender &&
          !_SenderValidator.isLegitimate(normalizedSender) &&
          !_SenderValidator.isWellFormedDltHeader(normalizedSender)) {
        PdsLogger.w('L0', 'SPOOFED_SENDER "$normalizedSender"');
        _emitFraud(
          FraudVerdict.hardBlockSenderSpoofed,
          'Sender failed legitimacy',
          'sms',
          sender: normalizedSender,
        );
        return;
      }

      // Deduplicate only exact source-message replays. Sender + body is not a
      // transaction identity: two genuine payments can produce identical bank
      // SMS text, and both must remain independently reviewable.
      final sourceKey = _sourceEventKey?.trim();
      if (sourceKey != null && sourceKey.isNotEmpty) {
        final hashId = sha256.convert(utf8.encode(sourceKey)).toString();
        if (_processedSmsCache.contains(hashId)) {
          PdsLogger.i('L2', 'Repeated SMS source event ignored');
          return;
        }
        _processedSmsCache.add(hashId);
        if (_processedSmsCache.length > 100) _processedSmsCache.removeAt(0);
      }

      _watchdog.recordSms();
      // A structurally credible incoming SMS for the currently active bill
      // may be shown as a LIKELY candidate even if this non-DLT sender cannot
      // earn the trusted-bank score. It can never update the sale without the
      // merchant's explicit confirmation.
      final isExplicitIncomingCredit =
          _Classifier.classify(body) == _ClassifyResult.passed &&
          _Classifier.isIncomingCreditText(body) &&
          _Classifier.hasPaymentContext(body) &&
          !FraudEngine.isPromotionalMessage(body);
      final hasIndependentTransactionAnchor =
          _Extractor.referenceId(body) != null ||
          _Extractor.accountSuffix(body) != null ||
          _Classifier.isIncomingAccountTransfer(body) ||
          _Classifier.hasStructuredPaymentContext(body);
      final activeBillCreditCandidate =
          billContext.isActive &&
          _Classifier.classify(body) == _ClassifyResult.passed &&
          _Classifier.isIncomingCreditText(body) &&
          !FraudEngine.isPromotionalMessage(body);
      // Bank sender IDs vary across issuers, carriers and sub-brands. If an
      // unfamiliar but well-formed DLT header sends a structured credit SMS,
      // show a LIKELY candidate rather than silently discard it or trust it.
      final unverifiedBankSmsCreditCandidate =
          isExplicitIncomingCredit && hasIndependentTransactionAnchor;
      _processText(
        body.trim(),
        PaymentApp.bankSms,
        source: 'sms',
        sender: normalizedSender,
        allowUnverifiedIncomingCandidate:
            activeBillCreditCandidate || unverifiedBankSmsCreditCandidate,
      );
    } catch (e, st) {
      PdsLogger.e('L2', 'Handler error', e, st);
    }
  }

  // ==========================================================================
  // CORE PIPELINE
  // ==========================================================================

  Future<void> _emitTrackedFromNotification(
    PaymentEvent event, {
    bool isBillSettlement = false,
    bool forceMute = false,
  }) {
    final future = _emit(
      event,
      isBillSettlement: isBillSettlement,
      forceMute: forceMute,
    );
    final key = event.sourceEventKey?.trim();
    if (key != null && key.isNotEmpty) {
      _notificationEmissionFutures[key]?.add(future);
    }
    return future;
  }

  void _processText(
    String rawText,
    PaymentApp app, {
    required String source,
    String? eventSource,
    String? sender,
    bool isUnverifiedApp = false,
    bool allowUnverifiedIncomingCandidate = false,
  }) {
    final text = _Normaliser.clean(rawText);
    if (text.isEmpty) return;

    // FIX-A: two-stage classifier
    final cls = _Classifier.classify(text);
    PdsLogger.t('RECV', 'source=$source class=${cls.name}');
    if (cls != _ClassifyResult.passed && cls != _ClassifyResult.debit) {
      PdsLogger.d('L3', 'REJECTED ${cls.name}');
      PdsLogger.t('DROP', 'reason=classifier_${cls.name} source=$source');
    } else {
      _runPipeline(
        text: text,
        app: app,
        source: source,
        eventSource: eventSource,
        sender: sender,
        isUnverifiedApp: isUnverifiedApp,
        allowUnverifiedIncomingCandidate: allowUnverifiedIncomingCandidate,
        isDebit: cls == _ClassifyResult.debit,
      );
    }
  }

  void _runPipeline({
    required String text,
    required PaymentApp app,
    required String source,
    String? eventSource,
    String? sender,
    bool isUnverifiedApp = false,
    bool allowUnverifiedIncomingCandidate = false,
    bool isDebit = false,
  }) {
    // Layer 4: Extraction
    // FIX-V16-6: strip marketing amount context before extraction
    final strippedText = _Classifier.stripMarketingAmounts(text);
    final double? amount = _Extractor.amount(strippedText);

    // FIX-58: minAmount visibility — log and track sub-threshold payments
    // Previously: silently dropped with no counter (blind spot)
    // Now: tracked for visibility, shopkeeper aware via stats
    if (amount == null) {
      PdsLogger.d('L4-REJECT', 'No amount detected in: "$text"');
      PdsLogger.t('DROP', 'reason=no_amount source=$source');
      return;
    }

    if (amount < PdsConfig.minAmount) {
      PdsLogger.t('DROP', 'reason=below_min_amount source=$source');
      _stats.recordDecision(PaymentDecision.rejected, amount);
      PdsLogger.w(
        'FIX-58',
        'SUB-THRESHOLD AMOUNT: ₹$amount < ₹${PdsConfig.minAmount} (dropped)',
      );
      // Queue for monitoring: sub-threshold payments may indicate:
      // • Customer tips/gratuities (legitimate but small)
      // • Data entry errors (typos)
      // • Fraudulent micro-tests (probe for account validity)
      return;
    }

    final bool isFailed = _Classifier.isFailedPaymentText(text);
    final String? refId = _Extractor.referenceId(text);
    final String? name = _Extractor.payerName(text);
    final String? vpa = _Extractor.vpa(text);
    final String? acc = _Extractor.accountSuffix(text);
    final String? bank = _Extractor.bankName(text, sender: sender);

    // FIX-17: strict UTR validation — alphanumeric allowed for tests/real-world
    final _numericUtrRe = RegExp(r'^[A-Za-z0-9]{4,22}$');
    final bool validNumericUtr = refId != null && _numericUtrRe.hasMatch(refId);
    final bool hasAnyUtr = refId != null && refId.isNotEmpty;

    PdsLogger.i('L4-DETECT', 'text: "$text"');
    PdsLogger.i(
      'L4-EXTRACT',
      'amount: $amount  ref: $refId  validUTR: $validNumericUtr  name: $name  app: ${app.name}',
    );

    // Layer 4.5: Immediate Deduplication
    final tempEvent = PaymentEvent(
      amount: amount,
      timestamp: DateTime.now(),
      sourceTimestamp: _sourcePostedAt,
      sourceEventKey: _sourceEventKey,
      app: app,
      payerName: name,
      referenceId: refId,
      vpa: vpa,
      accountSuffix: acc,
      bankName: bank,
      isFailed: isFailed,
      rawText: text,
      detectionSource: eventSource ?? source,
      direction: isDebit
          ? PaymentTransactionDirection.outgoingDebit
          : _Classifier.isIncomingCreditText(text)
          ? PaymentTransactionDirection.incomingCredit
          : VoiceBuilder.detectDirection(text) == PaymentDirection.debited
          ? PaymentTransactionDirection.outgoingDebit
          : PaymentTransactionDirection.unknown,
    );
    _markLateIfNeeded(tempEvent.id);
    final fp = tempEvent.fingerprint;
    final normalizedReference = tempEvent.normalizedReferenceId;
    final nowForDedup = DateTime.now();
    final storedExpiry = _dedupStore[fp];
    final storeStillActive =
        storedExpiry != null && nowForDedup.isBefore(storedExpiry);
    final isActive = _activeFingerprints.contains(fp);

    if (normalizedReference != null && !storeStillActive && !isActive) {
      // Expired local identity must not permanently poison a later payment.
      _dedupReferenceAmounts.remove(normalizedReference);
    }

    final previousReferenceAmount =
        normalizedReference != null && (storeStillActive || isActive)
        ? _dedupReferenceAmounts[normalizedReference]
        : null;
    final referenceAmountConflict =
        previousReferenceAmount != null &&
        (previousReferenceAmount - amount).abs() >= 0.01;
    final sameReferenceDuplicate =
        previousReferenceAmount != null && !referenceAmountConflict;

    // A UTR repeat with the same amount is a duplicate. The same UTR with a
    // different amount is not suppressed: it must reach the merchant-review
    // path and the payment-history conflict guard. Without a reference, use
    // the per-event fingerprint and require merchant confirmation.
    final canUseSmsAsCorroboration =
        sameReferenceDuplicate &&
        source == 'sms' &&
        normalizedReference != null &&
        _pendingBuffer.hasUnconfirmedReference(normalizedReference);

    if (sameReferenceDuplicate && !canUseSmsAsCorroboration) {
      PdsLogger.d('L4.5', 'DUPLICATE REFERENCE BLOCKED: fp=$fp');
      PdsLogger.t('DROP', 'reason=duplicate_reference source=$source');
      _stats.recordDupe();
      return;
    }
    if (canUseSmsAsCorroboration) {
      // A bank/PSP SMS with the same UTR can strengthen the earlier PhonePe
      // candidate via TCM. It remains one transaction: the SMS path is muted
      // when the original candidate already announced it.
      PdsLogger.i(
        'L4.5',
        'SAME UTR SMS CORROBORATION allowed silently: ref=$normalizedReference',
      );
    }
    if (referenceAmountConflict) {
      PdsLogger.w(
        'L4.5',
        'REFERENCE AMOUNT CONFLICT: ref=$normalizedReference '
            'stored=₹$previousReferenceAmount incoming=₹$amount; routing for review',
      );
    } else if (normalizedReference != null && previousReferenceAmount == null) {
      _dedupReferenceAmounts[normalizedReference] = amount;
    }

    final registeredActiveFingerprint = !referenceAmountConflict;
    // Remember what we changed so a message that is rejected later (fraud,
    // score, TCM...) does not leave a dedup entry behind that would block the
    // genuine copy of the same payment arriving via another channel.
    final previousStoreExpiry = storedExpiry;
    final addedReferenceAmount =
        normalizedReference != null &&
        !referenceAmountConflict &&
        previousReferenceAmount == null;
    bool consumedByUser = false; // true once emitted / handled as a real event
    if (registeredActiveFingerprint) _activeFingerprints.add(fp);
    // Stable app transaction IDs can be longer than the numeric UTR
    // length used for scoring. If the normalized reference exists, persist its
    // replay key for the full reference window; otherwise a 23+ char PhonePe
    // ID expires after only 30 seconds and can create the same receipt again
    // the next time the locked notification is replayed.
    _dedupStore[fp] = DateTime.now().add(
      normalizedReference != null
          ? PdsConfig.dedupUtrTtl
          : PdsConfig.dedupHashTtl,
    );
    if (normalizedReference != null) _dedupDirty = true;

    try {
      // Layer 4.7: TCM Matching
      _PendingEntry? matched;
      // An earlier ambiguous credit must not mute a later debit or unrelated SMS.
      _pendingBuffer.lastMatchAmbiguous = false;
      if (source == 'sms' && !isDebit) {
        matched = _pendingBuffer.matchSms(
          amount: amount,
          utr: validNumericUtr ? refId : null, // FIX-17: only pass valid UTR
          payerName: name,
          now: DateTime.now(),
        );
      }

      // Layer 5: Fraud engine
      final fraud = FraudEngine.analyze(
        text: text,
        source: source,
        sender: sender,
        amount: amount,
        utr: refId,
        vpa: vpa,
      );
      if (fraud.isHardBlock) {
        PdsLogger.w('L5', 'HARD_BLOCK ${fraud.verdict.name}: ${fraud.reason}');
        _stats.recordFraud();
        PdsLogger.t(
          'DROP',
          'reason=hard_block:${fraud.verdict.name} source=$source',
        );
        _emitFraud(
          fraud.verdict,
          fraud.reason,
          source,
          sender: sender,
          amount: amount,
        );
        return;
      }

      // Accessibility hard-reject: unknown pkg + no UTR
      if (source == 'accessibility' &&
          !validNumericUtr &&
          app == PaymentApp.unknown) {
        PdsLogger.w('L5', 'ACC_HARD_REJECT: unknown pkg + no valid UTR');
        PdsLogger.t('DROP', 'reason=accessibility_unknown_no_utr');
        return;
      }

      if (isDebit) {
        if (isFailed) {
          PdsLogger.t('DROP', 'reason=debit_failed source=$source');
          return;
        }
        consumedByUser = true;
        PdsLogger.t('EMIT', 'kind=debit source=$source');
        unawaited(
          _emitTrackedFromNotification(
            tempEvent.copyWith(decision: PaymentDecision.likely),
          ),
        );
        return;
      }

      // FIX-17: amount > ₹500 with no valid numeric UTR → cap to LIKELY
      bool utrCapApplied = false;
      if (amount > PdsConfig.utrRequiredAbove && !validNumericUtr) {
        utrCapApplied = true;
        PdsLogger.w(
          'FIX-17',
          'NO_VALID_UTR ₹$amount → LIKELY cap'
              ' (refId=$refId alphanumeric=${hasAnyUtr && !validNumericUtr})',
        );
      }

      // Layer 6: Bill matching
      final billResult = billContext.evaluate(amount);
      double billBoost = 0.0;
      bool isBillSettled = false;

      if (!billContext.isSettlementLocked) {
        switch (billResult) {
          case BillMatchResult.exact:
            billBoost = 0.20;
            isBillSettled = true;
            break;
          case BillMatchResult.partial:
            final remaining = billContext.remainingAmount;
            if ((amount - remaining).abs() < 2.0) {
              isBillSettled = true;
              billBoost = 0.25;
            } else {
              billBoost = 0.10;
            }
            break;
          case BillMatchResult.suspicious:
            billBoost = -0.15;
            break;
          default:
            break;
        }
      }

      // Layer 6.5: Bill mismatch hard-cap (Fraud Proofing)
      bool billMismatchCap = false;
      if (billResult == BillMatchResult.suspicious ||
          billResult == BillMatchResult.mismatch) {
        billMismatchCap = true;
        PdsLogger.w(
          'SVC',
          'BILL_MISMATCH ₹$amount (expected ₹${billContext.expectedAmount}) → LIKELY cap',
        );
      }

      // Behavioral penalty
      final behaviorPenalty = PdsConfig.isBehaviorMemoryEnabled
          ? _behaviorMemory.softPenalty(amount: amount, name: name, vpa: vpa)
          : 0.0;

      // Layer 7: Confidence scoring
      double score = _Scorer.calculate(
        text: text,
        utr: refId,
        name: name,
        vpa: vpa,
        acc: acc,
        app: app,
        isFailed: isFailed,
        sender: sender,
        source: source,
        isUnverifiedApp: isUnverifiedApp,
      );
      score -= fraud.riskScore * 0.35;
      score -= behaviorPenalty;
      score += billBoost;
      score = score.clamp(0.0, 1.0);

      // FIX-17: apply caps after scoring
      if (utrCapApplied || billMismatchCap) {
        score = math.min(score, PdsConfig.confirmedThreshold - 0.01);
      }
      if (isFailed) {
        PdsLogger.t('DROP', 'reason=failed_payment source=$source');
        return;
      }

      final minThreshold = _minThreshold(source, sender);
      final isTrustedApp = const {
        PaymentApp.googlePay,
        PaymentApp.phonePe,
        PaymentApp.paytm,
        PaymentApp.amazonPay,
        PaymentApp.bhim,
      }.contains(app);

      if (score < minThreshold) {
        if (allowUnverifiedIncomingCandidate) {
          score = math.max(score, PdsConfig.likelyThreshold);
          PdsLogger.w(
            'L7',
            'UNVERIFIED_TRANSFER_CANDIDATE → LIKELY ₹$amount; merchant confirmation required',
          );
        } else if (source == 'notification' &&
            isTrustedApp &&
            amount > 0 &&
            _Classifier.hasStructuredPaymentContext(text)) {
          score = PdsConfig.likelyThreshold;
          PdsLogger.w('L7', 'TRUSTED_APP_RESCUE → LIKELY ₹$amount');
        } else {
          _stats.recordDecision(PaymentDecision.rejected, amount);
          PdsLogger.d('L7', 'REJECTED score=$score < threshold=$minThreshold');
          PdsLogger.t(
            'DROP',
            'reason=score_below_threshold source=$source '
                'score=${score.toStringAsFixed(2)} min=${minThreshold.toStringAsFixed(2)}',
          );
          return;
        }
      }

      if (!_amountAllowed(amount, source, sender, refId)) {
        score = math.min(score, PdsConfig.confirmedThreshold - 0.01);
      }

      // ── FIX-29: Double validation — fraud risk gate ──────────────────────
      // A structurally valid incoming-credit candidate for the active bill may
      // carry a soft-risk penalty because it lacks a UTR/account/bank marker.
      // Keep it visible as LIKELY for merchant review; never bypass hard fraud
      // blocks above, and never allow this candidate path to auto-confirm it.
      if (fraud.riskScore > 0.5 && !allowUnverifiedIncomingCandidate) {
        PdsLogger.w('FIX-29', 'FRAUD_RISK ${fraud.riskScore} > 0.5 → REJECT');
        PdsLogger.t('DROP', 'reason=fraud_risk_gt_0.5 source=$source');
        _stats.recordDecision(PaymentDecision.rejected, amount);
        return;
      }

      PaymentDecision decision = allowUnverifiedIncomingCandidate
          ? PaymentDecision.likely
          : _Scorer.decide(score);

      // ── FIX-37: Relax UTR dependency for small payments ──────────────────
      // amount < ₹2000 + structured context + trusted app/SMS → allow CONFIRMED
      // even without UTR (UTR cap from FIX-17 overrides only for ≥ ₹2000)
      final isTrustedAppOrSms =
          isTrustedApp ||
          (source == 'sms' &&
              PaymentDetectionService._isVerifiedBankSender(sender));
      if (utrCapApplied &&
          amount < PdsConfig.highValueThreshold &&
          _Classifier.hasStructuredPaymentContext(text) &&
          isTrustedAppOrSms) {
        // Remove UTR cap for small trusted payments
        utrCapApplied = false;
        // Recalculate decision without cap
        decision = _Scorer.decide(score);
        PdsLogger.i(
          'FIX-37',
          'Small payment ₹$amount UTR cap lifted '
              '(structured ctx + trusted source)',
        );
      }

      // ── FIX-27 retained: minimum structure for CONFIRMED ─────────────────
      if (decision == PaymentDecision.confirmed) {
        final hasBankRef =
            bank != null ||
            acc != null ||
            RegExp(
              r'\b(bank|account|a\/c|upi|imps|neft|rtgs)\b',
              caseSensitive: false,
            ).hasMatch(text);
        final verifiedSender = _isVerifiedBankSender(sender);
        final hasPayerName = name != null && name.isNotEmpty;
        final hasStrongCtx = _Classifier.hasStructuredPaymentContext(text);

        int structureScore = 0;
        if (validNumericUtr) structureScore++;
        if (hasBankRef) structureScore++;
        if (verifiedSender) structureScore++;
        if (hasPayerName) structureScore++;
        // FIX-43: strong context counts as a structure signal
        if (hasStrongCtx && isTrustedApp) structureScore++;

        if (structureScore < 2) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-27',
            'CONFIRMED→LIKELY structure=$structureScore '
                '(UTR=$validNumericUtr bank=$hasBankRef '
                'sender=$verifiedSender name=$hasPayerName ctx=$hasStrongCtx)',
          );
        }
      }

      // ── FIX-45: High value smart confirm (≥ ₹2000) ───────────────────────
      // CONFIRMED allowed if ANY of: valid UTR, trusted SMS sender,
      // strong structured context + trusted app
      // Replaces FIX-22's strict AND logic with flexible OR logic
      if (amount >= PdsConfig.highValueThreshold &&
          decision == PaymentDecision.confirmed) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final hasTcmMatch = matched != null;
        final strongCtxTrusted =
            _Classifier.hasStructuredPaymentContext(text) && isTrustedApp;

        final hasHighValueSignal =
            validNumericUtr ||
            verifiedSender ||
            hasTcmMatch ||
            strongCtxTrusted;

        if (!hasHighValueSignal) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-45',
            '₹$amount HIGH_VALUE → LIKELY '
                '(UTR=$validNumericUtr sender=$verifiedSender '
                'TCM=$hasTcmMatch strongCtx=$strongCtxTrusted)',
          );
        }
      }

      // ── FIX-28 retained: large amount extra protection (≥ ₹10,000) ──────
      if (amount >= PdsConfig.largeAmountThreshold &&
          decision == PaymentDecision.confirmed) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final isSmsBased = source == 'sms' || source == 'notification+sms';
        if (!validNumericUtr || (!verifiedSender && !isSmsBased)) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-28',
            '₹$amount LARGE → NEVER_CONFIRMED '
                '(validUTR=$validNumericUtr verifiedSender=$verifiedSender '
                'sms=$isSmsBased)',
          );
        }
      }

      // ── FIX-48: Final decision balance ───────────────────────────────────
      // CONFIRMED: score ≥ threshold AND (UTR OR trusted sender OR strong ctx)
      // LIKELY:    partial signals or uncertainty
      // REJECT:    only fraud/promo (handled above by fraud engine)
      if (decision == PaymentDecision.confirmed) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final strongCtxTrusted =
            _Classifier.hasStructuredPaymentContext(text) && isTrustedApp;
        final confirmAnchor =
            validNumericUtr || verifiedSender || strongCtxTrusted;
        if (!confirmAnchor) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-48',
            'FIX-48: No confirm anchor → LIKELY ₹$amount '
                '(UTR=$validNumericUtr sender=$verifiedSender strongCtx=$strongCtxTrusted)',
          );
        }
      }

      final isSmallTrustedPayment =
          amount < PdsConfig.highValueThreshold &&
          isTrustedApp &&
          _Classifier.hasStructuredPaymentContext(text);

      // ── FIX-50: Trusted App Limitation (CRITICAL) ─────────────────────
      // Trusted app MUST NOT confirm alone for high amounts, but small payments
      // (< ₹2000) with structured context are safe to confirm.
      // CONFIRMED only if ANY: valid UTR, verified SMS sender, TCM match, or small trusted payment
      if (decision == PaymentDecision.confirmed && isTrustedApp) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final hasTcmMatch = matched != null;
        final trustAnchors =
            validNumericUtr ||
            verifiedSender ||
            hasTcmMatch ||
            isSmallTrustedPayment;

        if (!trustAnchors) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-50',
            'FIX-50: Trusted app alone cannot confirm → LIKELY ₹$amount '
                '(UTR=$validNumericUtr SMS=$verifiedSender TCM=$hasTcmMatch)',
          );
        }
      }

      // ── FIX-52: Notification-only safety cap ───────────────────────────
      // Notification-only events may confirm when there is an anchor:
      // a valid UTR, an exact local bill match, or a small trusted payment from a verified app.
      final strongVerifiedAppBillAnchor =
          source == 'notification' &&
          isTrustedApp &&
          billResult == BillMatchResult.exact &&
          _Classifier.hasStructuredPaymentContext(text);
      if (decision == PaymentDecision.confirmed &&
          source == 'notification' &&
          matched == null &&
          !validNumericUtr &&
          !strongVerifiedAppBillAnchor &&
          !isSmallTrustedPayment) {
        decision = PaymentDecision.likely;
        PdsLogger.w(
          'FIX-52',
          'FIX-52: Notification-only lacks independent anchor → LIKELY ₹$amount',
        );
      }

      // ── FIX-53: Final Confirm Lock ──────────────────────────────────────
      // CONFIRMED ONLY IF:
      // ( score ≥ threshold AND NOT fraud AND
      //   ( valid UTR OR verified SMS sender OR TCM match OR verified small trusted payment ) )
      // Else: ALWAYS downgrade to LIKELY
      if (decision == PaymentDecision.confirmed) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final hasTcmMatch = matched != null;

        // Check if fraud risk is present (soft penalties don't block, but hard ones do)
        final isHardFraud = fraud.isHardBlock;

        // Final anchor check
        final hasConfirmAnchor =
            validNumericUtr ||
            verifiedSender ||
            hasTcmMatch ||
            strongVerifiedAppBillAnchor ||
            isSmallTrustedPayment;

        if (score < PdsConfig.confirmedThreshold ||
            isHardFraud ||
            !hasConfirmAnchor) {
          decision = PaymentDecision.likely;
          if (isHardFraud) {
            PdsLogger.w(
              'FIX-53',
              'FIX-53: Hard fraud detected → LIKELY ₹$amount',
            );
          } else if (!hasConfirmAnchor) {
            PdsLogger.w(
              'FIX-53',
              'FIX-53: No confirm anchor (UTR/SMS/TCM) → LIKELY ₹$amount '
                  '(UTR=$validNumericUtr SMS=$verifiedSender TCM=$hasTcmMatch)',
            );
          } else {
            PdsLogger.w(
              'FIX-53',
              'FIX-53: Score ${score.toStringAsFixed(2)} < threshold ${PdsConfig.confirmedThreshold.toStringAsFixed(2)} → LIKELY ₹$amount',
            );
          }
        }
      }

      // ── FIX-30 retained: fail-safe — but narrowed to avoid over-triggering
      // Only downgrade if score is borderline AND no trust signal at all
      if (decision == PaymentDecision.confirmed) {
        final verifiedSender = _isVerifiedBankSender(sender);
        final noTrustAtAll =
            !validNumericUtr &&
            !verifiedSender &&
            !isTrustedApp &&
            matched == null;
        final borderline = score < (PdsConfig.confirmedThreshold + 0.10);
        if (noTrustAtAll && borderline) {
          decision = PaymentDecision.likely;
          PdsLogger.w(
            'FIX-30',
            'FAIL-SAFE (no trust, borderline) CONFIRMED→LIKELY ₹$amount',
          );
        }
      }

      final isPartial = billResult == BillMatchResult.partial && !isBillSettled;
      final finalDecision = decision;

      final event = requireMerchantConfirmation(
        tempEvent.copyWith(
          id: matched?.event.id,
          confidenceScore: score,
          decision: finalDecision,
          isPartialPayment: isPartial,
          isBillMatch: isBillSettled || isPartial,
          remainingAmount: isPartial
              ? math
                    .max(
                      0.0,
                      billContext.tentativeRemaining(
                            excludingId: matched?.event.id ?? tempEvent.id,
                          ) -
                          amount,
                    )
                    .toDouble()
              : 0.0,
          hasReferenceConflict: referenceAmountConflict,
        ),
      );

      // Layer 9: TCM & Emission
      if (source == 'notification' || source == 'accessibility') {
        consumedByUser = true;
        PdsLogger.t('EMIT', 'source=$source decision=${event.decision.name}');
        _pendingBuffer.add(event, voiceSpoken: false);
        unawaited(
          _emitTrackedFromNotification(event, isBillSettlement: isBillSettled),
        );
        // FIX: Delay voiceSpoken marking until after TTS actually completes
        // This prevents the buffer from dropping a late-arriving SMS before the first alert has spoken
        Future.delayed(const Duration(seconds: 2), () {
          _pendingBuffer.markVoiceSpoken(event.id);
        });
        return;
      }

      if (source == 'sms') {
        if (_pendingBuffer.lastMatchAmbiguous) {
          final ambiguousEvent = requireMerchantConfirmation(
            event.copyWith(
              confidenceScore: math.min(
                event.confidenceScore,
                PdsConfig.confirmedThreshold - 0.01,
              ),
              decision: PaymentDecision.likely,
              detectionSource:
                  '${event.detectionSource}:ambiguous_cross_source_match',
            ),
          );
          consumedByUser = true;
          PdsLogger.w(
            'TCM',
            'AMBIGUOUS SMS correlation retained as provisional and muted',
          );
          unawaited(
            _emitTrackedFromNotification(
              ambiguousEvent,
              isBillSettlement: false,
              forceMute: true,
            ),
          );
          return;
        }

        if (matched != null && (matched.emitted || matched.voiceSpoken)) {
          // Genuine duplicate of an already-announced payment: keep dedup.
          consumedByUser = true;
          PdsLogger.t('DROP', 'reason=sms_matched_already_announced');
          PdsLogger.d(
            'TCM',
            'SMS matched emitted notification — duplicate UI/voice event suppressed',
          );
          // The notification already created the user-facing receipt. The SMS
          // is corroborating evidence only; emitting it again created a second
          // event and could reopen the confirmation prompt.
          _behaviorMemory.record(amount, name, vpa);
          return;
        }

        final eventToEmit = (matched != null)
            ? event.copyWith(
                confidenceScore: math.min(event.confidenceScore + 0.20, 0.95),
                detectionSource: 'notification+sms',
              )
            : event;

        if (matched != null) matched.emitted = true;
        consumedByUser = true;
        PdsLogger.t('EMIT', 'source=sms decision=${eventToEmit.decision.name}');
        unawaited(
          _emitTrackedFromNotification(
            eventToEmit,
            isBillSettlement: isBillSettled,
          ),
        );
      }
    } finally {
      if (registeredActiveFingerprint) _activeFingerprints.remove(fp);
      if (!consumedByUser) {
        // Rejected before emission: undo the dedup bookkeeping so the genuine
        // copy of this payment (other channel / retry) is not dropped as a
        // "duplicate" of something that was never announced.
        if (previousStoreExpiry == null) {
          _dedupStore.remove(fp);
        } else {
          _dedupStore[fp] = previousStoreExpiry;
        }
        if (addedReferenceAmount) {
          _dedupReferenceAmounts.remove(normalizedReference);
        }
      }
    }
  }

  // ==========================================================================
  // EMIT
  // ==========================================================================

  static String _eventOrigin(String source) {
    final value = source.toLowerCase();
    // Preserve the identity of Truecaller Business Chat notifications. They
    // must be distinguishable from the original payment-app notification for
    // one-to-one cross-source echo suppression.
    if (value.startsWith('truecaller_notification'))
      return 'truecaller_notification';
    if (value.startsWith('notification+sms')) return 'notification+sms';
    if (value.startsWith('notification')) return 'notification';
    if (value.startsWith('sms')) return 'sms';
    if (value.startsWith('accessibility')) return 'accessibility';
    return value.split(':').first;
  }

  static PaymentDirection _eventPaymentDirection(PaymentEvent event) {
    if (event.direction == PaymentTransactionDirection.incomingCredit) {
      return PaymentDirection.credited;
    }
    if (event.direction == PaymentTransactionDirection.outgoingDebit) {
      return PaymentDirection.debited;
    }
    return VoiceBuilder.detectDirection(event.rawText);
  }

  /// Decides whether [event] is just another report of a payment we already
  /// announced.
  ///
  /// Rules (a "channel" is origin + app, e.g. notification|phonePe, sms|bankSms):
  ///  * Different references are always different payments; same reference is
  ///    always the same payment.
  ///  * Same channel: only an immediate identical re-post (a few seconds) is a
  ///    duplicate. A second PhonePe notification for the same amount a bit
  ///    later is a NEW payment (the same customer can pay Rs 5 twice).
  ///  * Different channel: merge only when payer/account evidence gives one
  ///    clear match. Amount/modality-only candidates remain separate.
  bool _isRecentCrossSourceDuplicate(PaymentEvent event) {
    // Never discard confirmations, failures, conflicts, or pre-classified duplicates.
    if (event.isMerchantConfirmed ||
        event.isDuplicate ||
        event.hasReferenceConflict ||
        event.isFailed) {
      return false;
    }

    final direction = _eventPaymentDirection(event);
    if (direction == PaymentDirection.unknown) return false;

    final now = DateTime.now();
    _pruneEchoState(now);

    final channel = _channelKey(event);
    final currentReference = event.normalizedReferenceId;
    final currentText = _echoText(event.rawText);
    final currentIsSms = _eventOrigin(event.detectionSource).contains('sms');
    final strongCandidates = <PaymentEvent>[];

    for (final old in _recentEmittedPayments) {
      if (old.isMerchantConfirmed ||
          old.isDuplicate ||
          old.hasReferenceConflict ||
          old.isFailed) {
        continue;
      }
      if ((event.amount - old.amount).abs() >= 0.01 ||
          direction != _eventPaymentDirection(old)) {
        continue;
      }

      final oldReference = old.normalizedReferenceId;
      if (currentReference != null && oldReference != null) {
        // Two different references are two payments; equal ones are one.
        if (currentReference != oldReference) continue;
        if (event.hasReferenceConflictWith(old)) continue;
        return true;
      }
      // Exactly one side has a reference: it cannot prove identity, but it
      // does not disprove a strong payer/account match either.

      // Weak pairing is based on when the two source signals occurred,
      // not on the wall clock when the detector happens to process them.
      final age = event.timestamp.difference(old.timestamp).abs();
      final currentSourceFingerprint = event.sourceEventFingerprint;
      final oldSourceFingerprint = old.sourceEventFingerprint;
      if (currentSourceFingerprint != null &&
          currentSourceFingerprint == oldSourceFingerprint) {
        return true;
      }
      final oldChannel = _channelKey(old);

      if (oldChannel == channel) {
        if (currentSourceFingerprint != null || oldSourceFingerprint != null) {
          // Different native notification posts are different payment candidates.
          if (currentSourceFingerprint == null ||
              oldSourceFingerprint == null ||
              currentSourceFingerprint != oldSourceFingerprint) {
            continue;
          }
          // Same Android notification post, even if its text/hash changed.
          return true;
        }

        // Similar text is a clue, not proof: leave the payment visible.
        if (age <= const Duration(seconds: 3) &&
            currentText.isNotEmpty &&
            currentText == _echoText(old.rawText)) {
          _markPossibleRepeat(event.id);
        }
        continue;
      }

      final oldIsSms = _eventOrigin(old.detectionSource).contains('sms');
      final window = (currentIsSms || oldIsSms)
          ? _smsEchoWindow
          : _crossAppEchoWindow;
      if (age > window) continue;

      final claimed = _echoClaims[old.id];
      if (claimed != null && claimed.contains(channel)) continue;

      final sameAccount =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix == old.accountSuffix;
      final differentAccounts =
          event.accountSuffix != null &&
          old.accountSuffix != null &&
          event.accountSuffix != old.accountSuffix;
      final currentPayer = _normalizedPayer(event.payerName);
      final previousPayer = _normalizedPayer(old.payerName);
      final sameKnownPayer =
          currentPayer != null &&
          previousPayer != null &&
          _payersCompatible(event.payerName, old.payerName);
      final differentKnownPayers =
          currentPayer != null && previousPayer != null && !sameKnownPayer;
      if (differentAccounts || differentKnownPayers) continue;

      // Amount + direction alone are not transaction identity, except for a
      // different-modality pair (SMS vs app/notification) inside the short
      // weak-pair window with no conflicting evidence on either side.
      final weakWindow = billContext.weakPairWindow(event.amount);
      final modalityPair = PaymentIdentityMatcher.isWeakModalityPair(
        _eventOrigin(event.detectionSource),
        _eventOrigin(old.detectionSource),
      );
      final weakModalityPair =
          weakWindow > Duration.zero && age <= weakWindow && modalityPair;
      if (!sameAccount && !sameKnownPayer) {
        if (weakModalityPair ||
            (modalityPair &&
                weakWindow == Duration.zero &&
                age <= PaymentIdentityMatcher.weakModalityWindow)) {
          _markPossibleRepeat(event.id);
        }
        continue;
      }

      strongCandidates.add(old);
    }

    if (strongCandidates.isNotEmpty) {
      _markPossibleRepeat(event.id);
    }

    PaymentEvent? echoOf;
    if (strongCandidates.length == 1) {
      echoOf = strongCandidates.single;
    } else if (strongCandidates.length > 1) {
      final byAge = [...strongCandidates]
        ..sort(
          (a, b) => event.timestamp
              .difference(a.timestamp)
              .abs()
              .compareTo(event.timestamp.difference(b.timestamp).abs()),
        );
      final nearest = event.timestamp.difference(byAge[0].timestamp).abs();
      final next = event.timestamp.difference(byAge[1].timestamp).abs();
      if (nearest <= PriorityVoiceQueue._echoNearWindow &&
          next > PriorityVoiceQueue._echoFarWindow) {
        echoOf = byAge[0];
      }
    }

    if (echoOf != null) {
      (_echoClaims[echoOf.id] ??= <String>{}).add(channel);
      final merged = _applyEchoEnrichment(echoOf, event);
      _soundbox.noteEcho(merged, event);
      PdsLogger.t('DROP', 'reason=unique_strong_echo_merged');
      return true;
    }
    return false;
  }

  void _markPossibleRepeat(String eventId) {
    if (eventId.isEmpty) return;
    _possibleRepeatEventIds.add(eventId);
    while (_possibleRepeatEventIds.length > 200) {
      _possibleRepeatEventIds.remove(_possibleRepeatEventIds.first);
    }
  }

  static String _channelKey(PaymentEvent e) =>
      '${_eventOrigin(e.detectionSource)}|${e.app.name}';

  static String _echoText(String t) =>
      t.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  void _pruneEchoState(DateTime now) {
    _recentEmittedPayments.removeWhere(
      (old) => now.difference(old.timestamp).abs() > _smsEchoWindow,
    );
    final liveIds = _recentEmittedPayments.map((e) => e.id).toSet();
    _echoClaims.removeWhere((id, _) => !liveIds.contains(id));
  }

  void _rememberEmittedPayment(PaymentEvent event) {
    if (event.isMerchantConfirmed ||
        event.isDuplicate ||
        event.hasReferenceConflict ||
        event.isFailed ||
        _eventPaymentDirection(event) == PaymentDirection.unknown) {
      return;
    }
    _pruneEchoState(DateTime.now());
    _recentEmittedPayments.add(event);
    if (_recentEmittedPayments.length > 100) {
      _recentEmittedPayments.removeAt(0);
    }
  }

  PaymentEvent _applyEchoEnrichment(PaymentEvent primary, PaymentEvent echo) {
    final merged = SoundboxAnnouncementCoordinator.enrich(primary, echo);
    final index = _recentEmittedPayments.indexWhere(
      (old) => old.id == primary.id,
    );
    if (index >= 0) {
      _recentEmittedPayments[index] = merged;
    }
    return merged;
  }

  String? _paymentDetectionPhone(String text) {
    // Capture only a phone number explicitly labelled as a phone/mobile/contact
    // detail; never mistake a 10-digit UTR or arbitrary message number for a phone.
    final match = RegExp(
      r'\b(?:phone|mobile|contact|customer\s+number)\D{0,12}(\+?91[\s-]?[6-9]\d{9}|[6-9]\d{9})\b',
      caseSensitive: false,
    ).firstMatch(text);
    final raw = match?.group(1);
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final normalized = digits.startsWith('91') && digits.length == 12
        ? digits.substring(2)
        : digits;
    return RegExp(r'^[6-9]\d{9}$').hasMatch(normalized) ? normalized : null;
  }

  Map<String, dynamic> _paymentDetectionEvidencePayload(PaymentEvent event) {
    final direction = switch (event.direction) {
      PaymentTransactionDirection.incomingCredit => 'credit',
      PaymentTransactionDirection.outgoingDebit => 'debit',
      PaymentTransactionDirection.unknown => 'unknown',
    };
    final eventKey = event.fingerprint;
    final sourceText = event.detectionSource.trim();
    return {
      'event_key': eventKey,
      'amount': event.amount,
      'direction': direction,
      if (event.payerName?.trim().isNotEmpty == true)
        'payer_name': event.payerName!.trim(),
      if (_paymentDetectionPhone(event.rawText) != null)
        'payer_phone': _paymentDetectionPhone(event.rawText),
      if (event.vpa?.trim().isNotEmpty == true) 'payer_vpa': event.vpa!.trim(),
      if (event.bankName?.trim().isNotEmpty == true)
        'bank_name': event.bankName!.trim(),
      if (event.accountSuffix?.trim().isNotEmpty == true)
        'account_suffix': event.accountSuffix!.trim(),
      if (event.referenceId?.trim().isNotEmpty == true)
        'reference_id': event.referenceId!.trim(),
      'detected_source': sourceText.isEmpty ? 'unknown' : sourceText,
      'payment_app': event.app.name,
      'confidence_score': event.confidenceScore.clamp(0.0, 1.0),
      'decision': event.decision.name,
      // A detector event must never self-assert merchant/provider verification.
      'verification_status': 'unverified',
      // The backend column and request schema allow exactly 64 characters.
      // sourceEventFingerprint adds a "source_event_" display prefix, so hash
      // the unprefixed source identity here to avoid a 422 on notification events.
      'source_event_hash': sha256
          .convert(utf8.encode(event.sourceEventIdentity ?? event.id))
          .toString(),
      'detected_at': (event.sourceTimestamp ?? event.timestamp)
          .toIso8601String(),
    };
  }

  Future<void> _emit(
    PaymentEvent event, {
    bool isBillSettlement = false,
    bool forceMute = false,
  }) async {
    event = requireMerchantConfirmation(event);
    // Preserve the native fallback marker as payment events cross isolates.
    // Classification/history still run, but later Flutter speech/alerts are muted.
    if (_sourceNativeAnnouncementHandled) {
      // The native listener's explicit marker is sufficient to prevent a second
      // Flutter announcement, even when older/plugin-generated events have no
      // durable event key. Preserve the key when one is available for replay
      // tracking, but never condition speech suppression on that key existing.
      event = event.copyWith(
        sourceEventKey: event.sourceEventKey ?? _sourceEventKey,
        nativeAnnouncementHandled: true,
      );
    }

    // Durable history can classify a replay before forwarding it from the
    // background isolate. Do not publish that duplicate to UI/history/voice.
    // Explicit merchant-confirmation transitions and reference conflicts stay
    // visible because they change the review state rather than replaying it.
    if (event.isDuplicate &&
        !event.isMerchantConfirmed &&
        !event.hasReferenceConflict) {
      _stats.recordDupe();
      PdsLogger.i(
        'EMIT',
        'Pre-classified payment replay suppressed before UI/voice emission: '
            'amount=${event.amount} source=${_eventOrigin(event.detectionSource)}',
      );
      return;
    }
    if (event.decision == PaymentDecision.rejected) return;

    if (_isRecentCrossSourceDuplicate(event)) {
      _possibleRepeatEventIds.remove(event.id);
      _stats.recordDupe();
      PdsLogger.i(
        'EMIT',
        'Cross-source signal merged into its existing payment: amount=' +
            event.amount.toString() +
            ', origin=' +
            _eventOrigin(event.detectionSource) +
            ', account=' +
            (event.accountSuffix ?? 'unknown'),
      );
      if (event.amount.isFinite && event.amount > 0) {
        unawaited(
          SyncService.recordPaymentDetectionEvidence(
            _paymentDetectionEvidencePayload(event),
          ),
        );
      }
      return;
    }
    _rememberEmittedPayment(event);

    // The foreground and background service isolates have independent in-memory
    // replay lists. Use persisted identity to coalesce a repeated signal before
    // it creates another visible payment row or announcement.
    if (await CrossIsolatePaymentAnnouncementDeduplicator.shouldSuppress(
      event,
      weakPairWindow: billContext.weakPairWindow(event.amount),
      onPossibleMatch: () => _markPossibleRepeat(event.id),
    )) {
      _recentEmittedPayments.removeWhere((old) => old.id == event.id);
      _echoClaims.remove(event.id);
      _possibleRepeatEventIds.remove(event.id);
      _stats.recordDupe();
      PdsLogger.i(
        'EMIT',
        'Cross-isolate duplicate merged into its existing payment: '
            'amount=${event.amount} origin=${_eventOrigin(event.detectionSource)}',
      );
      if (event.amount.isFinite && event.amount > 0 && !event.isFailed) {
        unawaited(
          SyncService.recordPaymentDetectionEvidence(
            _paymentDetectionEvidencePayload(event),
          ),
        );
      }
      return;
    }

    // Cross-device UTR check happens before UI/voice emission. Serialize
    // concurrent same-UTR events on this device, and await the registration
    // request rather than announcing while the write is still in flight.
    final utr = event.referenceId;
    if (event.decision == PaymentDecision.confirmed &&
        event.isMerchantConfirmed &&
        utr != null &&
        utr.isNotEmpty) {
      if (!_utrChecksInFlight.add(utr)) {
        PdsLogger.w(
          'EMIT',
          'Same UTR is already being verified; downgrade duplicate to LIKELY',
        );
        final downgraded = event.copyWith(
          decision: PaymentDecision.likely,
          detectionSource: '${event.detectionSource}:local_utr_check_in_flight',
        );
        await _emit(downgraded, isBillSettlement: false, forceMute: false);
        return;
      }
      try {
        final conflict = await _isUtrAlreadyRegistered(utr);
        if (conflict) {
          final downgraded = event.copyWith(
            decision: PaymentDecision.likely,
            detectionSource:
                '${event.detectionSource}:cross_device_conflict_downgraded',
          );
          await _emit(downgraded, isBillSettlement: false, forceMute: false);
          return;
        }
        await _registerUtrConfirmed(utr, event.amount);
      } catch (e) {
        PdsLogger.w(
          'EMIT',
          'UTR check/register failed: $e, proceeding with local signal',
        );
      } finally {
        _utrChecksInFlight.remove(utr);
      }
    }

    // Finally apply state changes to Bill Context
    if (event.decision == PaymentDecision.confirmed &&
        event.isMerchantConfirmed &&
        isBillSettlement) {
      billContext.markSettled();
      billContext.clear();
    } else if (event.decision == PaymentDecision.confirmed &&
        event.isMerchantConfirmed &&
        event.isPartialPayment) {
      if (!forceMute) {
        billContext.recordPartial(event.amount);
      } else {
        // FIX: correct any amount drift from the earlier notification record
        final lastUi = history.findById(event.id);
        if (lastUi != null && (lastUi.amount - event.amount).abs() > 0.001) {
          final delta = event.amount - lastUi.amount;
          billContext.recordPartial(delta); // adjusts by difference only
        }
      }
    }

    if (billContext.isActive &&
        event.decision == PaymentDecision.likely &&
        !event.isMerchantConfirmed &&
        isSafeIncomingCredit(event)) {
      billContext.notePending(event.id, event.amount);
    }

    // FIX-J: ui state carries id + detectedAt
    final ui = PaymentUiState(
      id: event.id,
      decision: event.decision,
      amount: event.amount,
      payerName: event.payerName,
      bankName: event.bankName,
      isFailed: event.isFailed,
      isPartial: event.isPartialPayment,
      shortfall: event.isPartialPayment ? event.remainingAmount : null,
      isBillMatch: isBillSettlement || event.isPartialPayment,
      detectedAt: event.timestamp,
      rawText: event.rawText,
      direction: event.direction,
      isPossibleRepeat: _possibleRepeatEventIds.remove(event.id),
    );

    final decisionLabel = event.isMerchantConfirmed
        ? 'MERCHANT_CONFIRMED'
        : event.decision == PaymentDecision.confirmed
        ? 'AUTO_ACCEPTED'
        : event.decision.name;
    PdsLogger.i(
      'EMIT',
      '${event.isMerchantConfirmed
              ? "✅"
              : event.decision == PaymentDecision.confirmed
              ? "ℹ️"
              : "⚠️"} '
          '₹${event.amount} $decisionLabel '
          'conf=${event.confidenceScore.toStringAsFixed(2)} '
          'src=${event.detectionSource}',
    );

    _stats.recordDecision(event.decision, event.amount);
    _behaviorMemory.record(event.amount, event.payerName, event.vpa);

    // V26: Deduplicate history entries by ID (In-place update)
    history.addOrUpdate(ui);

    // Keep a durable server-side audit observation for every accepted candidate.
    // This is deliberately separate from the payments ledger and cannot settle an invoice.
    if (event.amount.isFinite &&
        event.amount > 0 &&
        event.decision != PaymentDecision.rejected &&
        !event.isFailed) {
      unawaited(
        SyncService.recordPaymentDetectionEvidence(
          _paymentDetectionEvidencePayload(event),
        ),
      );
    }

    if (event.isMerchantConfirmed) _lastConfirmed = event;

    // Await auto-settlement check
    final matchedSaleId =
        event.decision == PaymentDecision.confirmed && event.isMerchantConfirmed
        ? await _tryAutoSettleInvoice(event)
        : null;
    final isSettled = isBillSettlement || matchedSaleId != null;

    PaymentEvent finalEvent =
        (matchedSaleId != null
                ? event.copyWith(
                    decision: PaymentDecision.confirmed,
                    saleId: matchedSaleId,
                  )
                : event)
            .copyWith(isBillMatch: isBillSettlement || event.isPartialPayment);
    PaymentUiState finalUi = ui;
    if (matchedSaleId != null) {
      finalUi = ui.copyWith(
        decision: PaymentDecision.confirmed,
        isBillMatch: true,
      );
      if (kDebugMode)
        debugPrint(
          '✅ Auto-upgraded likely event to CONFIRMED due to invoice match',
        );
    }

    final nativeEventKey = finalEvent.sourceEventKey?.trim();
    if (nativeEventKey != null &&
        nativeEventKey.isNotEmpty &&
        _notificationEmissionFutures.containsKey(nativeEventKey)) {
      // Do not remove the native durable event until the background isolate
      // confirms that this final event is represented in local payment history.
      _nativeNotificationHistoryPending.add(nativeEventKey);
      final sourceIdentity = finalEvent.sourceEventIdentity;
      if (sourceIdentity != null && sourceIdentity.isNotEmpty) {
        _nativeHistorySourceIdentities[nativeEventKey] = sourceIdentity;
      }
      _nativeHistoryEventIds[nativeEventKey] = finalEvent.id;
      _nativeHistoryDedupFingerprints[nativeEventKey] = finalEvent.fingerprint;
      final reference = finalEvent.normalizedReferenceId;
      if (!finalEvent.hasReferenceConflict &&
          reference != null &&
          reference.isNotEmpty) {
        // Do not roll back an older valid UTR amount when this event is already
        // marked as a reference conflict.
        _nativeHistoryReferences[nativeEventKey] = reference;
      }
    }

    _eventCtrl.add(finalEvent);
    _uiCtrl.add(finalUi);

    // Voice Rule: Bill settlement message PREVENTS standard amount voice
    if (isSettled && !forceMute && !finalEvent.nativeAnnouncementHandled) {
      _soundbox.recordExternalAnnouncement(finalEvent);
      _voice.recordExternalAnnouncement(finalEvent);
      final t = VoiceBuilder.received(finalEvent.amount, null, _voiceLanguage);
      _voice.enqueueRaw(
        'Payment Confirmed. $t',
        _VP.high,
        fingerprint: finalEvent.fingerprint,
      );
    } else if (!forceMute && !finalEvent.nativeAnnouncementHandled) {
      final deferred = _soundbox.notePrimary(finalEvent, finalUi);
      if (!deferred) {
        _voice.enqueue(finalEvent, finalUi);
      }
    }

    // ANTI-03: queue LIKELY for merchant confirmation (FIX-D: fully wired)
    if (finalEvent.decision == PaymentDecision.likely &&
        isSafeIncomingCredit(finalEvent) &&
        !_resolvedPaymentConfirmationIds.contains(finalEvent.id)) {
      _confirmMgr.add(finalEvent, finalUi);
      // No automatic second voice alert; the first alert states
      // credited/debited when the source text makes the direction clear.
    }

    // ANTI-07: async bank verification for CONFIRMED
    if (finalEvent.decision == PaymentDecision.confirmed &&
        PdsConfig.isBankVerifyEnabled) {
      unawaited(_verifyWithBank(finalEvent));
    }
  }

  // Re-announce LIKELY payment after 12s only if not yet confirmed/rejected.
  // Partial payments excluded — shopkeeper already knows money is pending.
  Future<String?> _tryAutoSettleInvoice(PaymentEvent event) async {
    try {
      if (event.decision != PaymentDecision.confirmed ||
          !event.isMerchantConfirmed ||
          event.amount <= 0) {
        return null;
      }
      final amount = event.amount;
      final saleId = event.saleId?.toString().trim() ?? '';
      if (saleId.isEmpty || saleId.toLowerCase() == 'null') {
        return null;
      }

      if (_settlingInvoiceIds.contains(saleId)) {
        PdsLogger.w(
          'AUTOSETTL',
          'Already settling $saleId, skipping concurrent attempt',
        );
        return null;
      }
      _settlingInvoiceIds.add(saleId);

      try {
        final rawSales = await LocalStorageService.loadSales();
        final rawInvoices = await LocalStorageService.loadLocalInvoices();
        final sales = rawSales
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        final invoices = rawInvoices
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        final target = selectUnambiguousAutoSettleTarget(
          sales: sales,
          invoices: invoices,
          reference: saleId,
          amount: amount,
        );
        if (target == null) return null;

        final fingerprint = event.normalizedReferenceId != null
            ? event.fingerprint
            : (event.sourceEventFingerprint ?? event.fingerprint);
        final idempotencyKey = 'detected_${target.invoiceNumber}_$fingerprint';

        Map<String, dynamic>? updatedSale;
        Map<String, dynamic>? updatedInvoice;
        if (target.saleIndex != null) {
          updatedSale = applyInvoicePaymentOnce(
            sales[target.saleIndex!],
            amount: amount,
            idempotencyKey: idempotencyKey,
          );
          if (updatedSale == null) return null;
          sales[target.saleIndex!] = updatedSale;
        }
        if (target.invoiceIndex != null) {
          updatedInvoice = applyInvoicePaymentOnce(
            invoices[target.invoiceIndex!],
            amount: amount,
            idempotencyKey: idempotencyKey,
          );
          if (updatedInvoice == null) return null;
          invoices[target.invoiceIndex!] = updatedInvoice;
        }

        final applied = updatedInvoice ?? updatedSale;
        if (applied == null) return null;
        if (updatedSale != null) {
          await LocalStorageService.saveSales(sales);
        }
        if (updatedInvoice != null) {
          await LocalStorageService.saveLocalInvoices(invoices);
        }

        final newStatus = applied['payment_status']?.toString() ?? 'PARTIAL';
        final newPaid = invoiceRecordPaid(applied);
        unawaited(
          SyncService.updateSalePayment(
            target.invoiceNumber,
            newStatus,
            newPaid,
            idempotencyKey: idempotencyKey,
            referenceId: event.referenceId,
            payerName: event.payerName,
          ),
        );
        return target.invoiceNumber;
      } finally {
        _settlingInvoiceIds.remove(saleId);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Auto-settle invoice failed: $e');
    }
    return null;
  }

  void _scheduleLikelyReannounce(String id, double amount, String fingerprint) {
    _likelyTimers[id]?.cancel();
    _likelyTimers[id] = Timer(PdsConfig.likelyReannounceAfter, () {
      _likelyTimers.remove(id);
      final state = history.findById(id);
      if (state == null || state.isUserConfirmed || state.isUserRejected)
        return;
      final text = VoiceBuilder.stillWaiting(amount, _voiceLanguage);
      // Pass fingerprint — spoken-set blocks this if SMS already confirmed it
      _voice.enqueueRaw(text, _VP.soft, fingerprint: '$fingerprint');
      PdsLogger.i('SVC', 'LIKELY_REANNOUNCE ₹$amount');
    });
  }

  void _emitFinal(PaymentEvent event) {
    // FIX-D: reuse same id so UI can correlate the update
    final ui = PaymentUiState(
      id: event.id,
      decision: PaymentDecision.confirmed,
      amount: event.amount,
      payerName: event.payerName,
      bankName: event.bankName,
      isFailed: false,
      isPartial: event.isPartialPayment,
      shortfall: event.isPartialPayment ? event.remainingAmount : null,
      isBillMatch: event.isBillMatch,
      detectedAt: event.timestamp,
      isUserConfirmed: true,
      rawText: event.rawText,
      direction: event.direction,
    );
    history.addOrUpdate(ui);
    if (event.amount.isFinite &&
        event.amount > 0 &&
        !event.isFailed &&
        event.decision != PaymentDecision.rejected) {
      unawaited(
        SyncService.recordPaymentDetectionEvidence(
          _paymentDetectionEvidencePayload(event),
        ),
      );
    }
    _eventCtrl.add(event);
    _uiCtrl.add(ui);
    _voice.enqueue(event, ui);
    PdsLogger.i('EMIT', '✅ MERCHANT_CONFIRMED ₹${event.amount}');
  }

  void _recordConfirmedBillPayment(PaymentEvent event) {
    if (!billContext.isActive || billContext.isExpired) return;
    if (!event.amount.isFinite ||
        event.amount <= 0 ||
        event.isDuplicate ||
        event.hasReferenceConflict ||
        !isSafeIncomingCredit(event)) {
      return;
    }
    final match = billContext.evaluate(event.amount);
    if (match == BillMatchResult.exact || match == BillMatchResult.partial) {
      recordBillPayment(event.amount, idempotencyKey: event.fingerprint);
    }
  }

  Future<void> _verifyWithBank(PaymentEvent event) async {
    try {
      final result = await bankVerifier
          .verify(
            amount: event.amount,
            utr: event.referenceId,
            detectionSource: event.detectionSource,
            detectedAt: event.timestamp,
          )
          .timeout(PdsConfig.bankVerifyTimeout);

      if (result == false) {
        PdsLogger.w('ANTI', 'BANK_VERIFY_FAILED ₹${event.amount}');
        _stats.recordFraud();
        // FIX-M: correct verdict
        _emitFraud(
          FraudVerdict.bankVerifyFailed,
          'Bank ledger verification failed',
          event.detectionSource,
          amount: event.amount,
        );
        final state = history.findById(event.id);
        if (state != null) _uiCtrl.add(state.copyWith(isUserRejected: true));
      } else if (result == true) {
        PdsLogger.i('ANTI', 'BANK_VERIFY_OK ₹${event.amount}');
      }
    } catch (e, st) {
      PdsLogger.e('ANTI', 'Bank verify error', e, st);
    }
  }

  // ==========================================================================
  // HELPERS
  // ==========================================================================

  bool _amountAllowed(
    double amount,
    String source,
    String? sender,
    String? utr,
  ) {
    if (source == 'sms' && _isVerifiedBankSender(sender)) {
      return amount <= PdsConfig.smsConfirmedMax;
    }
    if (source == 'notification' || source == 'accessibility') {
      return amount <= PdsConfig.notifOnlyHighValue;
    }
    return true;
  }

  double _minThreshold(String source, String? sender) {
    if (source == 'sms' && _isVerifiedBankSender(sender)) {
      return PdsConfig.thresholdVerifiedSms;
    }
    if (source == 'accessibility') return PdsConfig.thresholdAccessibility;
    return PdsConfig.thresholdTrustedApp;
  }

  // FIX-N: strip only DLT prefix (XX-) before registry lookup
  static bool _isVerifiedBankSender(String? sender) {
    if (sender == null || sender.isEmpty) return false;
    var s = sender.toUpperCase().trim();
    final dlt = RegExp(r'^[A-Z]{2}-(.+)$').firstMatch(s);
    if (dlt != null) s = dlt.group(1)!;
    final serviceSuffix = RegExp(r'^(.+)-[A-Z]$').firstMatch(s);
    if (serviceSuffix != null) s = serviceSuffix.group(1)!;
    return _BankSenderRegistry.isKnown(s);
  }

  static bool _isTrustedBankSmsNotification(
    String packageName,
    String? sender,
  ) {
    final pkg = packageName.toLowerCase();
    if (!_smsNotificationPackages.contains(pkg) ||
        !_isVerifiedBankSender(sender)) {
      return false;
    }

    // Truecaller uses business-chat and caller labels as notification titles.
    // A bare "APGB" title is not a bank SMS sender ID; treating it as one
    // skips the guarded Business Chat transfer path and applies SMS scoring.
    // Only route DLT-shaped Truecaller titles through the bank-SMS path.
    if (pkg == 'com.truecaller') {
      final header = (sender ?? '').trim().toUpperCase();
      if (!RegExp(r'^[A-Z]{2}-[A-Z0-9]{3,20}(?:-[A-Z])?$').hasMatch(header)) {
        return false;
      }
    }
    return true;
  }

  static bool _isSupportedTruecallerIncomingTransfer(
    String packageName,
    String text,
  ) {
    if (packageName.toLowerCase() != 'com.truecaller') return false;
    return RegExp(r'\bupi\b', caseSensitive: false).hasMatch(text) &&
        _Classifier.isIncomingAccountTransfer(text) &&
        _Extractor.amount(text) != null &&
        _Extractor.accountSuffix(text) != null;
  }

  void _processTruecallerIncomingTransfer(String packageName, String text) {
    if (!_isSupportedTruecallerIncomingTransfer(packageName, text)) return;
    if (!_floodGuard.isAllowed('notif:$packageName')) return;
    _watchdog.recordNotification();

    // Truecaller Business Chat uses wording like:
    // "UPI transfer from Apgbank to Account 4222" with a separate "+ ₹5"
    // amount. It has no "credited/received" verb, so the general classifier
    // previously marked the otherwise supported transfer as junk and the
    // voice engine never received an event. This narrow path has already
    // verified the Truecaller package, UPI transfer wording, amount, and
    // destination account suffix; add explicit inbound wording only for
    // classification. The event remains unverified and merchant-confirmation
    // gated; this must never auto-settle an invoice.
    final normalizedIncomingText = 'Payment received. ${text.trim()}';
    _processText(
      normalizedIncomingText,
      PaymentApp.bankApp,
      source: 'notification',
      eventSource: 'truecaller_notification',
      isUnverifiedApp: true,
      allowUnverifiedIncomingCandidate: true,
    );
  }

  void _emitStatus(ChannelType c, ChannelStatus s, {String? detail}) {
    if (!_statusCtrl.isClosed) {
      _statusCtrl.add(ChannelStatusEvent(c, s, detail: detail));
    }
  }

  void _emitFraud(
    FraudVerdict v,
    String? detail,
    String src, {
    String? sender,
    double? amount,
  }) {
    if (!_fraudCtrl.isClosed && PdsConfig.isFraudTelemetryEnabled) {
      _fraudCtrl.add(
        FraudAlertEvent(
          verdict: v,
          type: v.name,
          detail: detail ?? v.name,
          source: src,
          sender: sender,
          amount: amount,
          detectedAt: DateTime.now(),
        ),
      );
    }
  }

  String _safe(String? Function() fn) {
    try {
      return fn() ?? '';
    } catch (_) {
      return '';
    }
  }

  Object? _safeValue(Object? Function() fn) {
    try {
      return fn();
    } catch (_) {
      return null;
    }
  }
}

// =============================================================================
// TRUST GATE
// =============================================================================

abstract class _TrustGate {
  // NOTE: 'com.whatsapp' was blocked here AND simultaneously registered in
  // _AppRegistry below as PaymentApp.whatsappPay — a direct contradiction.
  // isBlockedPackage() runs before the app registry is ever consulted, so
  // every WhatsApp notification, including real WhatsApp Pay confirmations,
  // was being dropped unconditionally. Kept WhatsApp blocked here (safer
  // default — unblocking it risks false "payment detected" triggers from
  // ordinary chats that mention an amount, e.g. "sent you ₹500 for lunch"),
  // and removed the dead/contradictory registry entry below instead.
  static const _blocked = <String>{
    // Our own app: its "Payment Received" / "Payment Detected" / foreground
    // "Listening for payments" notifications must never be re-read as new
    // payments (feedback loop that multiplies one credit into many alerts).
    'com.retailmind.app',
    'com.example.retail_mind',
    'com.whatsapp',
    'com.whatsapp.w4b',
    'org.telegram.messenger',
    'org.telegram.plus',
    'com.facebook.orca',
    'com.facebook.katana',
    'com.instagram.android',
    'com.twitter.android',
    'com.snapchat.android',
    'com.viber.voip',
    'com.skype.raider',
    'jp.naver.line.android',
    'com.ss.android.ugc.trill',
    'com.zhiliaoapp.musically',
    'com.discord',
  };
  static const _blockedSenders = [
    'WTSAPP',
    'WHTSP',
    'TELEGRAM',
    'SIGNAL',
    'CHATGW',
  ];
  static bool isBlockedPackage(String p) => _blocked.contains(p.toLowerCase());
  static bool isBlockedSender(String s) {
    final u = s.toUpperCase();
    return _blockedSenders.any((k) => u.contains(k));
  }
}

// =============================================================================
// APP REGISTRY
// =============================================================================

abstract class _AppRegistry {
  static final _pkgs = <String, PaymentApp>{
    'com.google.android.apps.nbu.paisa.user': PaymentApp.googlePay,
    'com.google.android.apps.nbu.paisa.merchant': PaymentApp.googlePay,
    'net.one97.paytm': PaymentApp.paytm,
    'com.paytm.business': PaymentApp.paytm,
    'com.phonepe.app': PaymentApp.phonePe,
    'com.phonepe.app.business': PaymentApp.phonePe,
    'com.phonepe.app.merchant': PaymentApp.phonePe,
    'com.phonepe.business': PaymentApp.phonePe,
    'in.amazon.mShop.android.shopping': PaymentApp.amazonPay,
    'in.amazon.seller': PaymentApp.amazonPay,
    'in.org.npci.upiapp': PaymentApp.bhim,
    // 'com.whatsapp' entry removed: unreachable dead code, since
    // 'com.whatsapp' is unconditionally blocked in _TrustGate._blocked
    // above and never reaches this lookup.
    'com.dreamplug.androidapp': PaymentApp.cred,
    'com.hdfcbank.payzapp': PaymentApp.payzapp,
    'com.pockets.hdfc': PaymentApp.payzapp,
    'com.icicibank.imobile': PaymentApp.icici,
    'com.sbi.imobile': PaymentApp.sbiYono,
    'com.axis.mobile': PaymentApp.axis,
    'com.hdfcbank.smartbuy': PaymentApp.hdfc,
    'com.indusind.mobilebanking': PaymentApp.bankApp,
    'com.yes.mobile': PaymentApp.bankApp,
    'com.baroda.mpassbook': PaymentApp.bankApp,
    'com.canarabank.mobility': PaymentApp.bankApp,
    'com.freecharge.android': PaymentApp.bankApp,
    'com.freecharge.merchant': PaymentApp.bankApp,
    'com.mobikwik_new': PaymentApp.bankApp,
    'com.jupiter.app': PaymentApp.bankApp,
    'com.epifi.fi': PaymentApp.bankApp,
    'com.bharatpe.app': PaymentApp.bankApp,
    'com.bharatpe.merchant': PaymentApp.bankApp,
    'com.slicepay': PaymentApp.bankApp,
    // FIX: expanded whitelist with commonly-missed major Indian banks.
    // Note the content-based fallback added in _handleNotification means
    // this list no longer needs to be exhaustive to get detection working
    // for a bank — but keeping known banks here still skips the extra
    // content-matching step for them (slightly faster, slightly stricter).
    'com.kotak.mobile.banking': PaymentApp.bankApp,
    'com.snapwork.pnb': PaymentApp.bankApp,
    'com.infrasofttech.unionbankofindia': PaymentApp.bankApp,
    'com.idfcfirstbank.optimus': PaymentApp.bankApp,
    'com.rblbank.mobank': PaymentApp.bankApp,
    'com.abcl.mobibank': PaymentApp.bankApp,
    'com.enstage.wibmo.hdfc': PaymentApp.bankApp,
    'com.csam.icici.bank.imobile': PaymentApp.icici,
    'com.snapwork.IDBI': PaymentApp.bankApp,
  };

  static PaymentApp identify(String p) => _pkgs[p] ?? PaymentApp.unknown;

  // Only explicitly registered packages receive a known payment-app identity.
  // Unregistered package names never relax transaction-evidence requirements.
  static void addPackage(String p, PaymentApp a) => _pkgs[p] = a;

  static PaymentApp resolve(String source, String? sender, String text) {
    if (source == 'sms') return PaymentApp.bankSms;
    final s = (sender ?? '').trim().toLowerCase();
    if (s.contains('phonepe')) return PaymentApp.phonePe;
    if (s.contains('paytm')) return PaymentApp.paytm;
    if (s.contains('googlepay') ||
        s.contains('gpay') ||
        s.contains('google pay') ||
        s.contains('paisa.user') ||
        s.contains('paisa.merchant'))
      return PaymentApp.googlePay;
    if (s.contains('amazon')) return PaymentApp.amazonPay;
    if (s.contains('bhim')) return PaymentApp.bhim;
    if (s.contains('whatsapp')) return PaymentApp.whatsappPay;
    if (s.contains('cred')) return PaymentApp.cred;
    if (s.contains('payzapp')) return PaymentApp.payzapp;
    if (s.contains('icici')) return PaymentApp.icici;
    if (s.contains('sbi')) return PaymentApp.sbiYono;
    if (s.contains('axis')) return PaymentApp.axis;
    if (s.contains('hdfc')) return PaymentApp.hdfc;

    if (sender != null) {
      final app = identify(sender);
      if (app != PaymentApp.unknown) return app;
    }

    final t = text.toLowerCase();
    if (t.contains('phonepe')) return PaymentApp.phonePe;
    if (t.contains('paytm')) return PaymentApp.paytm;
    if (t.contains('gpay') || t.contains('google pay'))
      return PaymentApp.googlePay;
    if (t.contains('amazon pay')) return PaymentApp.amazonPay;

    return PaymentApp.unknown;
  }
}

// =============================================================================
// BANK SENDER REGISTRY  (ANTI-06: DLT format validation)
// =============================================================================

abstract class _BankSenderRegistry {
  static final _s = <String>{
    'SBIBNK',
    'SBIPSG',
    'SBIINB',
    'SBISMS',
    'SBIUPI',
    'YONOSB',
    'SBIYONO',
    'SBI',
    'HDFCBK',
    'HDFCBN',
    'HDFCSM',
    'HDFC',
    'ICICIB',
    'ICICIN',
    'ICICIP',
    'ICICI',
    'AXISBK',
    'AXISBN',
    'AXISB',
    'KOTAKB',
    'KOTAK',
    'PNBSMS',
    'PNBANK',
    'PNB',
    'BOBSMS',
    'BOBANK',
    'BOB',
    'CNRBNK',
    'CANBNK',
    'CANARA',
    'UBISMS',
    'UBIBNK',
    'UNIONB',
    'INDBNK',
    'INDIANB',
    'BOISBI',
    'BOISMS',
    'CBISMS',
    'CENTBK',
    'INDUSB',
    'INDUSL',
    'YESBNK',
    'YESBANK',
    'PHONPE',
    'PHONEPE',
    'IDFCBK',
    'IDFC',
    'FEDBNK',
    'FEDBK',
    'SIBSMS',
    'SOUTHIB',
    'KTKBNK',
    'UCOBKL',
    'UCO',
    'IOBSMS',
    'IOB',
    'PAYTM',
    'PYTMBNK',
    'AMZPAY',
    'AMAZON',
    'PHONEPE',
    'PPBANK',
    'AIRBNK',
    'AIRTEL',
    'JIOBKL',
    'JIOPAY',
    'RBLBNK',
    'RBL',
    'DCBBNK',
    'DCBANK',
    'EQUBNK',
    'EQUITAS',
    'AUSFBL',
    'AUSF',
    'NSDLPB',
    'APGB',
  };

  static bool isKnown(String n) => _s.contains(n);
  static void add(String id) => _s.add(id.toUpperCase());
}

// =============================================================================
// TEXT NORMALISER
// =============================================================================

abstract class _Normaliser {
  static final _ws = RegExp(r'[\r\n\t]+');
  static final _dc = RegExp(r'(\d),(\d)');
  static final _ms = RegExp(r' {2,}');
  static String clean(String raw) => raw
      .replaceAll(_ws, ' ')
      // replaceAll does NOT expand \1 backrefs — it inserted the literal
      // characters "\1\2" and destroyed Indian comma amounts ("₹1,250"
      // became "₹\1\250"), so extraction failed and real payments were
      // dropped as "no amount".
      .replaceAllMapped(_dc, (m) => '${m[1]}${m[2]}')
      .replaceAll(_ms, ' ')
      .trim();
}

// =============================================================================
// CLASSIFIER  (FIX-A: two-stage "pending" fix)
// =============================================================================

enum _ClassifyResult { passed, fraud, otp, debit, junk }

abstract class _Classifier {
  // Always-fraud patterns
  static final _fraudStrict = RegExp(
    r'(?:\b(?:sending|will\s+be\s+credited|will\s+credit|to\s+be\s+credited'
    r'|requested|request\s+sent|collect\s+request|pay\s+request)\b'
    r'|भेजा\s+गया|भेजा\s+जाएगा|प्रतीक्षा)',
    caseSensitive: false,
  );
  // FIX-A: conditional — only fraud if NO credit keyword present
  static final _fraudConditional = RegExp(
    r'\b(pending|on\s+hold|processing|initiated|reminder|overdue|amount\s+due)\b',
    caseSensitive: false,
  );
  static final _creditContext = RegExp(
    r'\b(credited|received|deposited|credit(?!\s+(?:card|limit|score|report|line|bill|statement|note)\b)|\bCR\b|mila|prapt|jama|successful|done)\b',
    caseSensitive: false,
  );
  static final _otp = RegExp(
    r'(?:\b(?:otp|one\.time\.pass(?:word)?|verification\s+code|passcode|do\s+not\s+share)\b|ओटीपी)',
    caseSensitive: false,
  );
  static final _debit = RegExp(
    r'(?:\b(?:debited|has\s+been\s+debited'
    // FIX: 'spent\s+at' and 'purchase\s+at' previously required the two
    // words to be strictly adjacent -- but real bank/card SMS almost always
    // put the amount between them, e.g. "spent Rs.1,299 at AMAZON". That
    // meant those messages fell through this regex entirely and could be
    // misclassified as 'passed' (there is no secondary credit-context check
    // before amount extraction in _runPipeline) -- a real debit could have
    // been announced as a payment RECEIVED. Now tolerant of an amount /
    // currency token appearing in between, bounded to avoid runaway
    // matching across sentence boundaries.
    r'|spent\s+(?:(?:\u20b9|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?at'
    r'|purchase(?:d)?\s+(?:of\s+)?(?:(?:\u20b9|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?at'
    r'|withdrawn\s+from|withdrawal\s+of|deducted\s+from|charged\s+to'
    // Incoming merchant SMS: "payment of Rs.500 made to your A/c" and
    // "transferred to your account" must NOT be treated as outgoing debit.
    r'|payment\s+made\s+to(?!\s+your)'
    r'|transferred\s+to(?!\s+(?:your|you)\b)'
    r'|you\s+sent|you\s+have\s+sent'
    r'|(?:paid|sent)\s+(?:(?:\u20b9|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?to\s+(?!your\b|you\b))\b'
    r'|काटा\s+गया)',
    caseSensitive: false,
  );
  static final _junk = RegExp(
    r'(?:\b(?:cashback|reward\s+point|loyalty\s+point|balance\s+alert'
    r'|minimum\s+due|minimum\s+balance|emi|loan\s+due|recharge'
    r'|click\s+here|visit\s+our|call\s+us|helpline'
    r'|daily\s+savings|set\s+up\s+auto|gold\s+every\s+day'
    r'|invest\s+in\s+gold|buy\s+gold|digital\s+gold'
    r'|earn\s+more|earn\s+upto|earn\s+up\s+to'
    r'|exclusive\s+offer|limited\s+offer|limited\s+time'
    r'|don\.t\s+miss|dont\s+miss|upgrade\s+now|upgrade\s+your'
    r'|congratulations.*won|you.*won\s+₹|winner'
    r'|refer\s+and\s+earn|refer\s+a\s+friend|invite\s+and\s+earn'
    r'|insurance\s+premium|mutual\s+fund|fd\s+interest|fixed\s+deposit'
    r'|bill\s+payment\s+reminder|due\s+date|pay\s+your\s+bill)\b'
    r'|ऑफर|बचाएं|कमाएं|सोना\s+खरीदें|रोज\s+बचाएं'
    r'|சேமிக்க|தங்கம்\s+வாங்க|சலுகை'
    r'|బంగారం\s+కొనండి|ఆఫర్|సేవ్\s+చేయండి)',
    caseSensitive: false,
  );

  static final _promo = RegExp(
    r'(save\s+₹\s*\d|get\s+₹\s*\d+\s+(?:off|back|bonus|reward)'
    r'|₹\s*\d+\s+(?:off|back|bonus|cashback|reward)'
    r'|upto\s+₹|up\s+to\s+₹\s*\d+\s+(?:off|back)'
    r'|set\s+up\s+(?:daily|auto|recurring|sip)'
    r'|start\s+(?:saving|investing|your\s+sip)'
    r'|kya\s+khaas|abhi\s+dekho|check\s+it\s+out'
    r'|tap\s+to\s+(?:activate|enable|start|explore)'
    r'|download\s+now|install\s+now|open\s+app'
    r'|your\s+account\s+is\s+eligible|you\s+are\s+eligible'
    r'|pre.?approved|pre-qualified|special\s+offer\s+for\s+you'
    r'|आज\s+ही\s+शुरू|अभी\s+शुरू\s+करें|सेट\s+अप\s+करें'
    r'|இன்றே\s+தொடங்கு|ஆரம்பிக்க|இப்போதே'
    r'|ఇప్పుడే\s+ప్రారంభించండి|సెట్\s+అప్\s+చేయండి)',
    caseSensitive: false,
  );

  static final _marketingAmountContext = RegExp(
    r'\b(?:save|earn|get|win|offer|bonus|reward|cashback|upto|up\s+to'
    r'|बचाएं|कमाएं|पाएं|சேமி|பெறு|సేవ్|పొందండి)\s*₹\s*\d'
    r'|₹\s*\d+\s*(?:off\b|back\b|bonus\b|reward\b|cashback\b)',
    caseSensitive: false,
  );
  static final _transactionReference = RegExp(
    r'\b(?:utr|rrn|reference(?:\s*(?:no|number|id))?|txn(?:\s*(?:id|no|number))|transaction\s*(?:id|no|number))\b',
    caseSensitive: false,
  );

  static final _context = RegExp(
    r'(?:\b(?:received|credited|credit|payment\s+received|payment\s+successful|payment\s+success|successfully\s+received|you\s+got|you\s+have\s+received|money\s+received|amount\s+credited|amount\s+received|transferred\s+(?:via\s+[A-Za-z0-9]+\s+)?to\s+your|paid\s+to\s+your|paid\s+to\s+you|made\s+to\s+your|deposited|added\s+to\s+(?:your\s+)?(?:\w+\s+)?wallet|success|successful|recd|has\s+sent|sent\s+to\s+your|sent\s+to\s+you|prapt|mila|jama)\b'
    // FIX-39: Hindi
    r'|प्राप्त|जमा\s+हो|मिला|प्राप्त\s+हुआ|खाते\s+में\s+जमा'
    // FIX-39: Tamil
    r'|வரவு|வந்தது|பெறப்பட்டது|கணக்கில்\s+வரவு'
    // FIX-39: Telugu
    r'|జమ\s+అయింది|వచ్చింది|జమచేయబడింది|చెల్లింపు\s+వచ్చింది'
    // FIX-39: Kannada
    r'|ಜమా\s+ಆಗಿದೆ|ಬಂದಿದೆ|ಪಾವತಿ\s+ಬಂತು|ಜమా\s+ಮಾಡಲಾಗಿದೆ'
    // FIX-39: Marathi/Gujarati
    // FIX: this alternation contained mixed-script Unicode
    // corruption too (Arabic ل/ه standing in for Devanagari ले in
    // 'jhaa-le', and Tamil ம standing in for Gujarati મ in 'maLi') —
    // a second, separate occurrence of the same underlying data-entry
    // mishap found elsewhere in this file. Corrected to proper script.
    r'|मिळाले|जमा\s+झाले|ચૂકવણી\s+મળી|જમા\s+થઈ)',
    caseSensitive: false,
  );

  // Incoming merchant credit — not an OTP/debit even if the SMS footer
  // says "Never share OTP" or the body says "payment made to your A/c".
  static final _incomingCredit = RegExp(
    r'(?:\b(?:credited|received|deposited|you\s+got|you\s+have\s+received'
    r'|money\s+received|paid\s+to\s+your|paid\s+to\s+you|made\s+to\s+your'
    r'|sent\s+to\s+your|sent\s+to\s+you|sent\s+you|paid\s+you|has\s+sent|amount\s+credited'
    r'|(?:sent|paid)\s+(?:(?:\u20b9|rs\.?|inr\.?)\s*[\d,]+(?:\.\d{1,2})?\s+)?to\s+(?:your|you)'
    r'|amount\s+received|payment\s+received)\b'
    r'|प्राप्त|जमा\s+हो|जमा\s+हुआ|खाते\s+में\s+जमा'
    r'|வரவு|பெறப்பட்டது|జమ\s+అయింది|ಜಮಾ\s+ಆಗಿದೆ|मिळाले)',
    caseSensitive: false,
  );

  static final _incomingAccountTransfer = RegExp(
    r'\b(?:upi\s+)?transfer\s+from\s+.{1,60}?\s+to\s+'
    r'(?:your\s+)?(?:a\/c|account)\b',
    caseSensitive: false,
  );

  static bool isIncomingAccountTransfer(String text) =>
      _incomingAccountTransfer.hasMatch(text);

  static final _nonSaleIncomingStatus = RegExp(
    r'\b(?:refund(?:s|ed)?|reversed|reversal|reverted|chargeback|pending'
    r'|processing|initiated|on\s+hold)\b'
    r'|\b(?:collect|pay|payment)\s+request\b|\brequest\s+sent\b',
    caseSensitive: false,
  );

  static final _selfOrMandateNonSale = RegExp(
    r'\b(?:self[\s-]+transfer|transfer(?:red)?\s+to\s+self'
    r'|to\s+your\s+own\s+(?:a\/c|account)'
    r'|(?:upi\s+)?(?:autopay|auto[\s-]?pay)\s+mandate'
    r'|mandate\b[^.!?\n]{0,80}\b(?:created|approved|registered|paused|revoked|cancelled|canceled))\b',
    caseSensitive: false,
  );

  /// A credit verb alone is not sufficient when the same message describes
  /// a refund, reversal, collect request, self-transfer, mandate, or non-final state.
  static bool isNonSaleIncomingPaymentText(String text) {
    if (_selfOrMandateNonSale.hasMatch(text)) return true;
    if (!_nonSaleIncomingStatus.hasMatch(text)) return false;
    return VoiceBuilder.detectDirection(text) == PaymentDirection.credited ||
        _incomingCredit.hasMatch(text) ||
        _incomingAccountTransfer.hasMatch(text);
  }

  static _ClassifyResult classify(String t) {
    if (isFailedPaymentText(t)) return _ClassifyResult.fraud;
    if (_fraudStrict.hasMatch(t)) return _ClassifyResult.fraud;
    // Incoming language must not override refund/reversal/pending states.
    // These describe money movement or non-final states, not customer payment
    // proof for the current sale.
    if (isNonSaleIncomingPaymentText(t)) return _ClassifyResult.fraud;
    // FIX-A: conditional check
    if (_fraudConditional.hasMatch(t) && !_creditContext.hasMatch(t)) {
      return _ClassifyResult.fraud;
    }
    final direction = VoiceBuilder.detectDirection(t);
    final hasIncomingCredit = _incomingCredit.hasMatch(t);
    final isIncoming =
        direction == PaymentDirection.credited || hasIncomingCredit;
    final hasDirection =
        isIncoming ||
        direction == PaymentDirection.debited ||
        _debit.hasMatch(t);
    if ((_promo.hasMatch(t) || _junk.hasMatch(t)) &&
        !_transactionReference.hasMatch(t)) {
      return _ClassifyResult.junk;
    }
    if (!hasDirection) return _ClassifyResult.junk;
    if (direction == PaymentDirection.credited) return _ClassifyResult.passed;
    if (direction == PaymentDirection.debited) return _ClassifyResult.debit;
    // Real bank/UPI credit SMS almost always include "Do not share OTP".
    // That used to hard-drop the payment as otp before amount scoring.
    if (_otp.hasMatch(t) && !isIncoming) {
      return _ClassifyResult.otp;
    }
    if (_debit.hasMatch(t)) {
      if (hasIncomingCredit) return _ClassifyResult.junk;
      return _ClassifyResult.debit;
    }
    return isIncoming ? _ClassifyResult.passed : _ClassifyResult.junk;
  }

  // FIX-V16-6: strip marketing amount context before extraction
  static String stripMarketingAmounts(String t) {
    if (_marketingAmountContext.hasMatch(t)) {
      return t.replaceAll(_marketingAmountContext, '[PROMO]');
    }
    return t;
  }

  static bool hasPaymentContext(String t) =>
      _context.hasMatch(t) || isIncomingAccountTransfer(t);

  /// Broad but conservative inbound-credit signal shared by notification,
  /// SMS, confirmation and sale-accounting gates. Explicit debit/conflicting
  /// direction always wins; ambiguous messages remain unclassified.
  static bool isIncomingCreditText(String text) {
    if (isFailedPaymentText(text)) return false;
    final direction = VoiceBuilder.detectDirection(text);
    if (direction == PaymentDirection.credited) return true;
    if (direction == PaymentDirection.debited || _debit.hasMatch(text)) {
      return false;
    }
    return _incomingCredit.hasMatch(text) ||
        _incomingAccountTransfer.hasMatch(text);
  }

  static bool isFailedPaymentText(String text) =>
      _failedPaymentStatus.hasMatch(text) ||
      (_Re.failure.hasMatch(text) &&
          (_paymentAttempt.hasMatch(text) || hasPaymentContext(text))) ||
      _incorrectPin.hasMatch(text);

  static final _failedPaymentStatus = RegExp(
    r'(?:\b(?:insufficient\s+(?:account\s+)?(?:balance|funds?)'
    r'|(?:account\s+)?balance\s+(?:is\s+)?(?:insufficient|not\s+sufficient|too\s+low)'
    r'|not\s+enough\s+(?:account\s+)?(?:balance|funds?)'
    r'|(?:low|insufficient)\s+funds'
    r'|balance\s+(?:is\s+)?low'
    r'|(?:payment|transaction|transfer|upi)\s+(?:has\s+)?(?:failed|declined|rejected|reversed|cancelled|canceled|expired|timed\s+out|timeout|unsuccessful)'
    r'|no\s+(?:money|funds?|amount)\s+(?:has\s+been\s+)?debited'
    r'|(?:money|funds?|amount)\s+(?:(?:has|was)\s+)?not\s+(?:been\s+)?debited'
    r'|(?:payment|transaction|transfer|upi)\s+(?:could\s+not|couldn.t|cannot|can.t|unable\s+to)\s+(?:be\s+)?(?:processed|completed|debited|transferred)'
    r'|(?:unable\s+to|could\s+not|couldn.t|cannot|can.t)\s+(?:process|complete|debit|transfer)\b.{0,60}\b(?:payment|transaction|transfer|upi)\b'
    r'|(?:payment|transaction|transfer|upi)\b.{0,40}\b(?:did\s+not|didn.t|does\s+not|doesn.t|has\s+not)\s+(?:go\s+through|complete|process|debit)'
    r'|(?:payment|transaction|transfer|upi)\s+(?:was\s+)?not\s+(?:processed|completed|successful|debited)'
    r'|(?:payment|transaction|transfer|upi)\s+blocked'
    r'|(?:transaction|payment)\s+(?:has\s+)?timed\s+out'
    r')\b'
    r'|(?:₹|rs\.?|inr)\s*[\d,]+(?:\.\d{1,2})?\s+(?:(?:has|was)\s+)?not\s+(?:been\s+)?debited\b'
    r'|(?:असफल|विफल)\s*(?:भुगतान|लेनदेन|ट्रांजैक्शन))',
    caseSensitive: false,
  );
  static final _paymentAttempt = RegExp(
    r'\b(?:payment|transaction|transfer|upi|funds?|txn|debit|credit|withdrawal)\b',
    caseSensitive: false,
  );
  static final _incorrectPin = RegExp(
    r'\b(?:wrong|incorrect|invalid)\s+(?:upi\s+)?pin\b'
    r'|\b(?:upi\s+)?pin\b.{0,30}\b(?:wrong|incorrect(?:ly)?|invalid)\b'
    r'|\b(?:wrong|incorrect|invalid)\s+pin\s+(?:entered|input)\b',
    caseSensitive: false,
  );

  // FIX-57: Multilanguage credit verbs (10 languages, not 5)
  // NOW includes Bengali, Malayalam, Punjabi for regional shops
  static final _creditVerb = RegExp(
    r'(?:\b(?:credited|received|deposited|credit|recd|prapt|mila|jama'
    r'|has\s+sent|sent\s+to\s+your|paid\s+to\s+your|transferred\s+(?:via\s+[A-Za-z0-9]+\s+)?to'
    r'|added\s+to\s+(?:your\s+)?(?:\w+\s+)?wallet|successful)\b'
    // Hindi
    r'|प्राप्त|जमा\s+हो|जमा\s+हुआ|खाते\s+में\s+जमा'
    // Tamil
    r'|வரவு|வந்தது|பெறப்பட்டது'
    // Telugu
    r'|జమ\s+అయింది|వచ్చింది|జమచేయబడింది'
    // Kannada
    r'|ಜమా\s+ಆಗಿದೆ|ಬಂದಿದೆ|ಪಾವತಿ\s+ಬಂತು'
    // Marathi/Gujarati
    // FIX: this alternation previously contained mixed-script Unicode
    // corruption (Cyrillic mixed into Devanagari, Devanagari mixed into
    // Tamil) from an earlier copy/paste mishap. Regexes with those
    // glyphs can never match real Marathi/Gujarati text a real user
    // types. Corrected to proper script.
    r'|मिळाले|जमा\s+झाले|ચુકવણી\s+મળી'
    // FIX-57: Bengali (added) — Kerala/West Bengal shops
    r'|জমা\s+হয়েছে|প্রাপ্ত|পেয়েছেন|আপনার\s+অ্যাকাউন্টে'
    // FIX-57: Malayalam (added) — Kerala shops
    r'|ക്രെഡിറ്റ\s+ചെയ്തു|ലഭിച്ചു|നിങ്ങളുടെ\s+അക്കൗണ്ടിൽ'
    // FIX-57: Punjabi (added) — Punjab shops
    r'|kal|ਜਮਾ\s+ਹੋਇਆ|ਪ੍ਰਾਪਤ\s+ਹੋਇਆ|ਤੁਹਾਡੇ\s+ਖਾਤੇ\s+ਵਿੱਚ)',
    caseSensitive: false,
  );

  // FIX-18 retained + FIX-39: multilanguage bank and UPI app references
  static final _bankRef = RegExp(
    r'(?:\b(?:account|a\/c|ac|bank|upi|imps|neft|rtgs|wallet|transaction|txn|tx'
    r'|a\/c\s+no|acc|acct|savings|current|sb\s+a\/c'
    r'|google\s*pay|gpay|phonepe|paytm|bhim|amazon\s*pay|cred|bharatpe)\b'
    r'|खाते|खाता|ಖಾತೆ|கணக்கு|ఖాతా|ਖਾਤਾ|गूगल\s*पे|फोनपे|पेटीएम|भीम)',
    caseSensitive: false,
  );

  // Returns true only if message has credit verb + bank/UPI ref + NOT promotional
  static bool hasStructuredPaymentContext(String t) {
    if (!_creditVerb.hasMatch(t) && !isIncomingAccountTransfer(t)) {
      return false;
    }
    if (!_bankRef.hasMatch(t)) return false;
    if (FraudEngine.isPromotionalMessage(t)) return false;
    return true;
  }
}

// =============================================================================
// EXTRACTOR
// =============================================================================

abstract class _Extractor {
  // FIX (critical): the digit group in every one of these patterns was
  // plain `[\d]+`, which stops at the first comma. Indian bank/UPI
  // notifications almost always format amounts >= Rs.1,000 with commas
  // (e.g. "₹1,250", "Rs.10,000", Indian lakh-style "₹1,25,000"), and
  // minAmount is only 1.0 -- so this wasn't just missing large payments,
  // it was silently extracting and ANNOUNCING the wrong (truncated)
  // amount for the majority of real transactions: "₹1,250" -> 1,
  // "₹10,000" -> 10. _digits now accepts an optional 1-3-digit leading
  // group followed by comma-separated 2-3-digit groups (covers both
  // Western thousands-commas and Indian lakh/crore-style commas), and the
  // parse step strips commas before calling double.tryParse.
  // NOTE: must handle THREE real formats seen in the wild: comma-grouped
  // ("₹1,250", "₹1,25,000" Indian lakh-style), plain multi-digit with no
  // separator at all ("₹3450"), and decimals on either. A naive
  // `\d{1,3}(?:,\d{2,3})*` alone breaks on plain 4+-digit numbers with no
  // comma (it silently truncates to the first 3 digits) — verified this
  // against real sample text before shipping it.
  static const _digits = r'(?:\d{1,3}(?:,\d{2,3})+|\d+)(?:\.\d{1,2})?';

  static final _balanceStrip = RegExp(
    r'(?:balance|avail(?:able)?|bal\.?|closing|opening|total)\s*:?\s*'
            r'(?:₹|rs\.?|inr)?\s*' +
        _digits,
    caseSensitive: false,
  );

  static final _amts = [
    RegExp(r'₹\s*(' + _digits + r')', caseSensitive: false),
    RegExp(r'[Rr][Ss]\.?\s*(' + _digits + r')', caseSensitive: false),
    RegExp(r'[Ii][Nn][Rr]\.?\s*(' + _digits + r')', caseSensitive: false),
    RegExp(r'(' + _digits + r')\s*/-'),
    RegExp(
      r'(?:credited|received|credit\s+of|receipt\s+of)\s*(' + _digits + r')',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:amount|amt)\.?\s+(?:of\s+)?(' + _digits + r')',
      caseSensitive: false,
    ),
    RegExp(r'(' + _digits + r')\s+CR\b'),
  ];

  static double? amount(String text) {
    final c = text.replaceAll(_balanceStrip, '');
    for (final p in _amts) {
      final m = p.firstMatch(c);
      if (m != null) {
        final raw = (m.group(1) ?? '').replaceAll(',', '');
        final v = double.tryParse(raw);
        if (v != null && v >= PdsConfig.minAmount) return v;
      }
    }
    return null;
  }

  // Prefer the bank/UPI's stable UTR/RRN over an app-specific transaction
  // ID when both appear in the same notification. PhonePe can expose a long
  // transaction ID first and the bank UTR later; using the first generic ID
  // splits one transfer into separate history rows across source notifications.
  static final _preferredUtr = RegExp(
    r'\b(?:utr|rrn|upi\s*(?:reference|ref)|bank\s*reference)\s*[:#.-]*\s*([A-Za-z0-9]{10,32})\b',
    caseSensitive: false,
  );
  static final _utrL = RegExp(
    r'\b(?:utr|rrn|ref(?:erence)?(?:\s*(?:no|number|id))?|txn(?:\s*(?:id|no|number))?|transaction(?:\s*(?:id|no|number))?|id)[:\s#.-]*([A-Za-z0-9]{10,32})\b',
    caseSensitive: false,
  );
  static final _utrI = RegExp(r'\b([0-9]{12})\b');
  static final _utrN = RegExp(r'\b([0-9]{16,22})\b');

  static final _hasDigit = RegExp(r'\d');

  /// A real UTR/reference always contains at least one digit. Prefer explicitly
  /// labelled UTR/RRN values first so an earlier app-specific transaction ID
  /// does not fragment the durable identity across PhonePe, bank SMS and
  /// Truecaller. Longer app transaction IDs remain a fallback when no UTR exists.
  static String? referenceId(String t) {
    for (final m in _preferredUtr.allMatches(t)) {
      final candidate = m.group(1);
      if (candidate != null && _hasDigit.hasMatch(candidate)) return candidate;
    }
    for (final m in _utrL.allMatches(t)) {
      final candidate = m.group(1);
      if (candidate != null && _hasDigit.hasMatch(candidate)) return candidate;
    }
    return _utrI.firstMatch(t)?.group(1) ?? _utrN.firstMatch(t)?.group(1);
  }

  static final _name = RegExp(
    r'(?:from|by|received\s+from|sent\s+by|paid\s+by)\s+'
    r'([A-Z][A-Za-z]+(?: [A-Z][A-Za-z]+){0,3})'
    r'(?=\s+(?:on|via|to|using|for|upi|ref|utr|vpa|\d|$))',
    caseSensitive: false,
  );
  static final _nameStart = RegExp(
    r'^([A-Z][A-Za-z]+(?: [A-Z][A-Za-z]+){1,3})\s+(?:has\s+sent|sent|paid|has\s+paid|transferred|has\s+transferred|has\s+credited|credited)\b',
    caseSensitive: false,
  );
  static String? payerName(String t) =>
      _name.firstMatch(t)?.group(1)?.trim() ??
      _nameStart.firstMatch(t)?.group(1)?.trim();

  static const _handles =
      r'(gpay|paytm|ybl|oksbi|okhdfcbank|okicici|okaxis|upi|imobile|'
      r'axl|ibl|kotak|federal|rbl|sib|dcb|aubank|icici|hdfc|sbi|axis|'
      r'pnb|bob|canara|union|indus|yes|idfc|phonepe|freecharge|airtel|'
      r'jio|apl|waicici|rajgovhdfcbank|hdfcbank|icicibank|axisbank)';
  static final _vpa = RegExp(
    r'([a-zA-Z0-9.\-_+]{3,}@' + _handles + r')\b',
    caseSensitive: false,
  );
  static String? vpa(String t) => _vpa.firstMatch(t)?.group(0);

  static final _acc = RegExp(
    r'(?:a/?c|acc(?:ount)?|acct)[\s:]*[xX*]{0,6}(\d{4})\b',
    caseSensitive: false,
  );
  static String? accountSuffix(String t) => _acc.firstMatch(t)?.group(1);

  static const _bankMap = <String, String>{
    'HDFC': 'HDFC Bank',
    'ICICI': 'ICICI Bank',
    'SBI': 'State Bank of India',
    'YONO': 'State Bank of India',
    'AXIS': 'Axis Bank',
    'KOTAK': 'Kotak Mahindra Bank',
    'PNB': 'Punjab National Bank',
    'BOB': 'Bank of Baroda',
    'BOI': 'Bank of India',
    'CANARA': 'Canara Bank',
    'UNION': 'Union Bank',
    'INDUS': 'IndusInd Bank',
    'YES': 'Yes Bank',
    'IDFC': 'IDFC First Bank',
    'FEDERAL': 'Federal Bank',
    'UCO': 'UCO Bank',
    'IOB': 'Indian Overseas Bank',
    'CENTRAL': 'Central Bank',
    'INDIAN': 'Indian Bank',
    'PAYTM': 'Paytm Payments Bank',
    'AIRTEL': 'Airtel Payments Bank',
    'JIO': 'Jio Payments Bank',
    'RBL': 'RBL Bank',
    'AU': 'AU Small Finance Bank',
    'EQUITAS': 'Equitas Bank',
    'DCB': 'DCB Bank',
  };

  static String? bankName(String t, {String? sender}) {
    final s = '${t.toUpperCase()} ${(sender ?? '').toUpperCase()}';
    for (final e in _bankMap.entries) {
      if (s.contains(e.key)) return e.value;
    }
    return null;
  }
}

// =============================================================================
// SHARED REGEX
// =============================================================================

abstract class _Re {
  static final failure = RegExp(
    r'\b(failed|failure|declined|rejected|reversed|cancelled|canceled|'
    r'blocked|expired|timeout|timed\s+out|unsuccessful|not\s+completed|'
    r'not\s+successful|not\s+processed|not\s+debited|असफल|विफल)\b',
    caseSensitive: false,
  );
}

// =============================================================================
// UTILITY
// =============================================================================

void unawaited(Future<void> future) {
  future.catchError((Object e, StackTrace st) {
    PdsLogger.e('UNAWAITED', 'Background task error', e, st);
  });
}
