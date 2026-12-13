import 'live_translated_text.dart';
import 'package:flutter/material.dart';
import 'sharing_intent_service.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:collection';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';
import 'catalog_working_set.dart';
import 'product_sale_validator.dart';
import 'low_memory_performance.dart';
import 'widgets/live_ai_voice_indicator.dart';
import 'secure_token_storage.dart';
import 'secure_preferences_service.dart';
import 'scoped_shared_preferences.dart';
import 'app_localizations.dart';
import 'localization.dart';
import 'sync_queue_manager.dart';
import 'stock_alert_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode, debugPrint;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import 'guided_voice_service.dart';
import 'guided_field_controls.dart';
import 'visual_widgets.dart';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher_string.dart';
import 'app_bottom_nav.dart';
import 'payment_announcement_service.dart';
import 'payment_detection_service.dart';
import 'notification_access_disclosure.dart';
import 'payment_event.dart';
import 'payment_background_service.dart';
import 'sale_payment_echo_policy.dart';
import 'voice_billing_assistant.dart';
import 'features/billing/retailmind_feature_gate.dart';
import 'roman_indian_voice_normalizer.dart';
import 'bill_generator_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path/path.dart' as p;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import 'udhar_reminder_service.dart';
import 'printer_service.dart';
import 'printer_settings_page.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'inventory_management_service.dart';
import 'sale_service.dart';
import 'sale_payment_policy.dart';
import 'pos_checkout_status.dart';
import 'first_sale_coach.dart';
import 'tutorial_service.dart';
import 'analytics_engine.dart';
import 'format_helper.dart';
import 'local_storage_service.dart';
import 'inventory_stock_helper.dart';
import 'scheme_engine.dart';
import 'gst_calculator.dart';
import 'package:vibration/vibration.dart';
import 'session_management.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'data_validation_service.dart';

// API Endpoints
const String salesCreateEndpoint = '/api/invoices/sync';
const String salesGetEndpoint = '/api/invoices';

class SalesEntryPage extends StatefulWidget {
  final String? pendingWhatsappText;
  final String? pendingWhatsappOrderId;
  final bool openVoiceOnStart;
  const SalesEntryPage({
    super.key,
    this.pendingWhatsappText,
    this.pendingWhatsappOrderId,
    this.openVoiceOnStart = false,
  });

  @override
  State<SalesEntryPage> createState() => _SalesEntryPageState();
}

class _SalesEntryPageState extends State<SalesEntryPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final GlobalKey _productCoachKey = GlobalKey();
  final GlobalKey _voiceCoachKey = GlobalKey();
  final GlobalKey _saveCoachKey = GlobalKey();
  bool _showFirstSaleCoach = false;
  List<Map<String, TextEditingController>> entries = [];
  bool isLoading = false;
  String message = '';
  double totalAmount = 0.0;
  double totalSubtotal = 0.0; // pre-tax sum
  double totalCgst = 0.0; // CGST half of all GST
  double totalSgst = 0.0; // SGST half of all GST
  bool _withTax = false; // GST Toggle State (Disabled by Default)
  final TextEditingController customerPhoneController = TextEditingController();
  final TextEditingController customerNameController = TextEditingController();
  String _currentCustomerAddress = '';
  int? _lastAddedRowIndex = -1;
  double _schemeDiscount = 0.0;
  double _flashSaleDiscount = 0.0;
  Map<String, dynamic>? _activeFlashSale;
  DateTime? _lastFlashSaleSyncAt;
  String _activeSchemeName = '';
  String _paymentAnnounceLang = 'en-IN'; // 🎙️ Payment announcement language

  // 🔧 PERFORMANCE OPTIMIZATION: Batch state updates to reduce setState calls
  final List<VoidCallback> _pendingStateUpdates = [];
  bool _isUpdatingState = false;

  /// Batch multiple state updates into a single setState
  void _batchStateUpdate(VoidCallback update) {
    _pendingStateUpdates.add(update);

    if (!_isUpdatingState) {
      _isUpdatingState = true;
      // Delay slightly to collect more updates
      Future.microtask(() {
        if (!mounted) return;
        setState(() {
          for (final update in _pendingStateUpdates) {
            update();
          }
          _pendingStateUpdates.clear();
        });
        _isUpdatingState = false;
      });
    }
  }

  /// Update multiple state values in a single setState
  void _updateMultipleStateValues({
    String? message,
    bool? isLoading,
    List<Map<String, TextEditingController>>? entries,
    double? totalAmount,
    double? totalSubtotal,
    double? totalCgst,
    double? totalSgst,
    bool? withTax,
    double? schemeDiscount,
    double? flashSaleDiscount,
    String? activeSchemeName,
  }) {
    setState(() {
      if (message != null) this.message = message;
      if (isLoading != null) this.isLoading = isLoading;
      if (entries != null) this.entries = entries;
      if (totalAmount != null) this.totalAmount = totalAmount;
      if (totalSubtotal != null) this.totalSubtotal = totalSubtotal;
      if (totalCgst != null) this.totalCgst = totalCgst;
      if (totalSgst != null) this.totalSgst = totalSgst;
      if (withTax != null) _withTax = withTax;
      if (schemeDiscount != null) _schemeDiscount = schemeDiscount;
      if (flashSaleDiscount != null) _flashSaleDiscount = flashSaleDiscount;
      if (activeSchemeName != null) _activeSchemeName = activeSchemeName;
    });
  }

  // Haptic Feedback Helpers
  Future<void> _hapticLight() async {
    if (!kIsWeb && await Vibration.hasVibrator()) {
      Vibration.vibrate(duration: 50);
    }
    HapticFeedback.lightImpact();
  }

  Future<void> _hapticMedium() async {
    if (!kIsWeb && await Vibration.hasVibrator()) {
      Vibration.vibrate(duration: 100);
    }
    HapticFeedback.mediumImpact();
  }

  Future<void> _hapticHeavy() async {
    if (!kIsWeb && await Vibration.hasVibrator()) {
      Vibration.vibrate(duration: 200);
    }
    HapticFeedback.heavyImpact();
  }

  Future<void> _hapticSuccess() async {
    if (!kIsWeb && await Vibration.hasVibrator()) {
      Vibration.vibrate(pattern: [100, 50, 100]);
    }
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(milliseconds: 100), () {
      HapticFeedback.lightImpact();
    });
  }

  void _onVoiceOrderParsed(List<Map<String, dynamic>> items) {
    if (items.isEmpty || !mounted) return;

    final customItems = <String>[];
    final customItemsMissingPrice = <String>[];

    // Catalogue IDs are resolved only against this shop. If no local product
    // exists, accept the reviewed voice line as a custom bill item instead of
    // dropping it. A custom line deliberately has no barcode/SKU/product ID,
    // so the sale path cannot deduct stock from an unrelated catalogue row.
    for (final item in items) {
      final name = (item['name'] ?? item['product_name'] ?? '')
          .toString()
          .trim();
      final qty =
          ((item['qty'] ?? item['quantity']) as num?)?.toDouble() ?? 1.0;
      final price = (item['price'] as num?)?.toDouble() ?? 0.0;
      final productId = (item['product_id'] ?? item['id'] ?? '')
          .toString()
          .trim();
      final matchedProduct = _knownProducts.firstWhere((product) {
        // Sales history helps autocomplete only; it is not live inventory.
        if (product['source'] == 'Sales History') return false;
        final id =
            (product['id'] ??
                    product['product_id'] ??
                    product['productId'] ??
                    '')
                .toString();
        final productName =
            (product['product_name'] ??
                    product['name'] ??
                    product['productName'] ??
                    '')
                .toString()
                .trim()
                .toLowerCase();
        return (productId.isNotEmpty && id == productId) ||
            (name.isNotEmpty && productName == name.toLowerCase());
      }, orElse: () => <String, dynamic>{});

      if (name.isEmpty || !qty.isFinite || qty <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: LiveTranslatedText(
                'Could not add a voice item with an invalid name or quantity. Please review it manually.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        continue;
      }

      if (matchedProduct.isEmpty) {
        _addVoiceItem(
          name,
          qty,
          providedPrice: price.isFinite && price > 0 ? price : null,
          providedGst: double.tryParse(item['gst']?.toString() ?? ''),
          // Never carry a guessed barcode or SKU into an untracked line.
          providedBarcode: null,
          stockTracked: false,
        );
        customItems.add(name);
        if (!price.isFinite || price <= 0) {
          customItemsMissingPrice.add(name);
        }
        continue;
      }

      final barcode =
          (matchedProduct['barcode'] ??
                  matchedProduct['bar_code'] ??
                  matchedProduct['sku'] ??
                  matchedProduct['product_code'] ??
                  '')
              .toString()
              .trim();

      _addVoiceItem(
        (matchedProduct['product_name'] ?? matchedProduct['name'] ?? name)
            .toString(),
        qty,
        providedPrice: price > 0 ? price : null,
        providedGst: double.tryParse(item['gst']?.toString() ?? ''),
        providedBarcode: barcode.isEmpty ? null : barcode,
        stockTracked: true,
      );
    }

    if (mounted) {
      calculateTotal();
      if (customItems.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              'Added custom bill item(s): ${customItems.take(3).join(', ')}. '
              'Not in inventory; no stock will be deducted. Review before saving.',
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 6),
          ),
        );
      }

      // Missing price must not cause a recognized product to be discarded.
      // Offer a quick manual-price step after the lines have been added to the
      // bill draft. The user may skip it and enter prices in the normal fields.
      final hasMissingPrices = entries.any((entry) {
        final name = entry['item']?.text.trim() ?? '';
        final price = double.tryParse(entry['price']?.text.trim() ?? '');
        return name.isNotEmpty &&
            (price == null || !price.isFinite || price <= 0);
      });
      if (hasMissingPrices) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showMissingVoicePricesDialog());
        });
      }
    }
  }

  Future<void> _showMissingVoicePricesDialog() async {
    if (!mounted) return;

    final missingRows = entries.where((entry) {
      final name = entry['item']?.text.trim() ?? '';
      final price = double.tryParse(entry['price']?.text.trim() ?? '');
      return name.isNotEmpty &&
          (price == null || !price.isFinite || price <= 0);
    }).toList();

    if (missingRows.isEmpty) return;

    final priceControllers =
        <TextEditingController, Map<String, TextEditingController>>{};
    for (final row in missingRows) {
      priceControllers[TextEditingController()] = row;
    }

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => AlertDialog(
          title: const LiveTranslatedText('Add selling prices'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: priceControllers.entries.map((entry) {
                  final row = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['item']?.text.trim() ?? 'Product',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: entry.key,
                          autofocus: priceControllers.keys.first == entry.key,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            prefixText: '₹ ',
                            labelText: 'Selling price per unit',
                            hintText: 'Enter price',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const LiveTranslatedText('Add later'),
            ),
            FilledButton(
              onPressed: () {
                var applied = 0;
                for (final entry in priceControllers.entries) {
                  final value = double.tryParse(entry.key.text.trim());
                  if (value != null && value.isFinite && value > 0) {
                    entry.value['price']?.text = value.toStringAsFixed(
                      value == value.roundToDouble() ? 0 : 2,
                    );
                    applied++;
                  }
                }
                if (applied > 0 && mounted) {
                  setState(() {
                    calculateTotal();
                    message = '';
                  });
                }
                Navigator.of(dialogContext).pop();
                if (applied == 0 && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: LiveTranslatedText(
                        'No prices entered. The products remain in your draft; add prices before confirming the bill.',
                      ),
                    ),
                  );
                }
              },
              child: const LiveTranslatedText('Apply prices'),
            ),
          ],
        ),
      );
    } finally {
      for (final controller in priceControllers.keys) {
        controller.dispose();
      }
    }
  }

  Future<void> _shareOnWhatsApp() async {
    if (totalAmount == 0) return;

    final customerPhone = customerPhoneController.text.trim();
    if (customerPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LiveTranslatedText(
            'Please enter customer phone number first',
          ),
        ),
      );
      return;
    }

    final billText =
        "Hello ${customerNameController.text.trim()},\n\nYour bill from ${_shopNameForDynamicQr} is ₹${totalAmount.toStringAsFixed(2)}.\n\nItems:\n" +
        entries
            .where((e) => e['item']?.text.isNotEmpty ?? false)
            .map(
              (e) =>
                  "- ${e['item']?.text ?? ''}: ${e['qty']?.text ?? '1'} x ${e['price']?.text ?? '0'}",
            )
            .join("\n") +
        "\n\nTotal: ₹${totalAmount.toStringAsFixed(2)}\n\nThank you for shopping!";

    // Normalize to international digits for wa.me: strip formatting, drop a
    // leading trunk 0, and add 91 only for 10-digit local numbers. Previously
    // the code always prepended "91", breaking numbers that already had a
    // country code or were non-Indian.
    var digits = customerPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) digits = '91$digits';
    if (digits.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LiveTranslatedText(
              'Please enter a valid customer phone number first',
            ),
          ),
        );
      }
      return;
    }

    final url = "https://wa.me/$digits?text=${Uri.encodeComponent(billText)}";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LiveTranslatedText(
            'Could not open WhatsApp. Is it installed?',
          ),
        ),
      );
    }
  }

  Future<void> _openVoiceBillingAssistant() async {
    try {
      final catalogLoad = _productCatalogLoadFuture;
      if (catalogLoad != null) await catalogLoad;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        _styledSnackBar(
          'Could not load the product catalog: $error',
          isError: true,
        ),
      );
      return;
    }
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RetailMindFeatureGate(
          featureCode: 'voice_billing',
          child: Scaffold(
            appBar: AppBar(title: const LiveTranslatedText('Voice billing')),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: AppSpacing.paddingSm,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: VoiceBillingAssistant(
                      onOrderParsed: (items) {
                        _onVoiceOrderParsed(items);
                        if (mounted) Navigator.of(context).maybePop();
                      },
                      knownProducts: _knownProducts,
                      autoStart: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted) unawaited(_maybeStartFirstSaleCoach());
  }

  void _openVoiceBillingMenu() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: LiveTranslatedText(
                'Voice billing',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF111827),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.smart_display_rounded,
                color: Color(0xFF4F46E5),
              ),
              title: LiveTranslatedText(
                'Guided line items',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              subtitle: LiveTranslatedText(
                'Step-by-step — one product at a time',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _openVoiceBillingAssistant();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.graphic_eq_rounded,
                color: Color(0xFF10B981),
              ),
              title: LiveTranslatedText(
                'Speak full bill',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              subtitle: LiveTranslatedText(
                'Speak the full bill, review items, then confirm',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _openVoiceBillingAssistant();
              },
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
  }

  // For highlighting the recently scanned item
  bool _paymentSoundEnabled = true;
  String _paymentSoundLang = 'en-US';
  String _speechInputLang = 'en-US';
  AnnouncementMode _announcementMode = AnnouncementMode.shopkeeper;
  StreamSubscription<PaymentEvent>? _paymentSubscription;
  final List<PaymentEvent> _recentHistory = []; // HISTORY TRACKER
  final LinkedHashSet<String> _processedPaymentIds =
      LinkedHashSet<String>(); // FIX-1: bounded set with FIFO
  final List<PaymentEvent> _recentAppliedPaymentEvents = [];
  // Detection candidates are kept separately from applied receipts. This is
  // only for suppressing duplicate prompts across notification/SMS/Truecaller;
  // it never adds money to the sale or treats a candidate as verified.
  final List<PaymentEvent> _recentPaymentCandidates = [];
  // Reference identity is stronger than amount/time similarity. Keep a bounded
  // amount-aware map so a reused reference with a conflicting amount is flagged.
  final LinkedHashMap<String, PaymentEvent> _processedReferenceEvents =
      LinkedHashMap<String, PaymentEvent>();
  final List<PaymentEvent> _pendingPaymentConfirmations = [];
  final Set<String> _possibleRepeatConfirmationIds = <String>{};
  PaymentEvent? _confirmationInDialog;
  final Set<String> _queuedPaymentConfirmationIds = {};
  bool _paymentConfirmationDialogShowing = false;
  // FIX-UPI-LOOP: Session ID tied to the current bill — changes on every new bill so
  // stale LIKELY re-announce events from the singleton stream are discarded.
  String _billSessionId = '';
  DateTime? _lastScanTime; // 🛑 BARCODE DEBOUNCE
  double _scanFlashOpacity = 0.0; // ✨ Barcode scan visual feedback

  // Animation controllers
  late AnimationController _totalPulseController;
  late Animation<double> _totalPulse;
  late AnimationController _entranceController;
  late Animation<double> _entranceFade;
  late Animation<Offset> _entranceSlide;
  // Voice pulse animation controllers
  late List<AnimationController> _voicePulseControllers;

  // Voice Assistant State
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  bool _isListening = false;
  String _lastWords = '';
  double _voiceConfidence = 1.0;
  bool _speechEnabled = false;

  // â”€â”€ ADVANCED FUZZY MATCHING (Dice's Coefficient) for Noise Resistance â”€â”€
  double _calculateSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    // Check if one string contains the other (strong indicator)
    if (s1.contains(s2) || s2.contains(s1)) {
      return 0.85;
    }

    // Calculate Levenshtein distance (edit distance)
    final levenshteinScore = _levenshteinDistance(s1, s2);
    final maxLen = s1.length > s2.length ? s1.length : s2.length;
    final levScore = 1.0 - (levenshteinScore / maxLen);

    // Calculate bigram similarity
    Set<String> getBigrams(String str) {
      final bigrams = <String>{};
      for (int i = 0; i < str.length - 1; i++) {
        bigrams.add(str.substring(i, i + 2));
      }
      return bigrams;
    }

    final b1 = getBigrams(s1);
    final b2 = getBigrams(s2);
    final intersection = b1.intersection(b2).length;
    final bigramScore = b1.length + b2.length == 0
        ? 0.0
        : (2.0 * intersection) / (b1.length + b2.length);

    // Weighted average: 60% Levenshtein, 40% Bigram
    return (levScore * 0.6) + (bigramScore * 0.4);
  }

  int _levenshteinDistance(String s1, String s2) {
    List<int> costs = [];
    for (int i = 0; i <= s1.length; i++) {
      int lastValue = i;
      for (int j = 0; j <= s2.length; j++) {
        if (i == 0) {
          costs.add(j);
        } else if (j > 0) {
          int newValue = costs[j - 1];
          if (s1.codeUnitAt(i - 1) != s2.codeUnitAt(j - 1)) {
            newValue =
                1 +
                [
                  costs[j],
                  lastValue,
                  costs[j - 1],
                ].reduce((a, b) => a < b ? a : b);
          }
          costs[j - 1] = lastValue;
          lastValue = newValue;
        }
      }
      if (i > 0) {
        costs.add(lastValue);
      }
    }
    return costs.isEmpty ? 0 : costs.last;
  }

  // â”€â”€ VOICE CLEANING: Remove unwanted noise/filler â”€â”€
  String _cleanVoiceText(String input) {
    if (input.isEmpty) return '';

    // 1. Convert to lowercase for matching
    String text = input.toLowerCase();

    // 2. Remove common filler words & noise (Only true conversational fillers; never products or numbers)
    final List<String> noise = [
      'uhm',
      'uh',
      'ah',
      'like',
      'i mean',
      'you know',
      'basically',
      'actually',
      'please add',
      'please',
      'add',
      'item',
      'product',
      'ok',
      'alright',
      'stop',
      'the',
      'a',
      'next',
      'then',
      'sir',
      'kardo',
      'bhaiya',
      'bhai',
      'karo',
      'kar',
      'de',
      'le lo',
      'daal do',
    ];

    for (var word in noise) {
      text = text.replaceAll(RegExp('\\b${RegExp.escape(word)}\\b'), '');
    }

    // 3. Trim extra whitespace
    text = text.replaceAll(RegExp('\\s+'), ' ').trim();

    // 4. Proper Case (Capitalize first letter of each word)
    if (text.isEmpty) return '';
    return text
        .split(' ')
        .map((str) {
          if (str.isEmpty) return str;
          return str[0].toUpperCase() + str.substring(1);
        })
        .join(' ');
  }

  Future<void> _startListeningForItem(TextEditingController controller) async {
    final hasPermission = await _speechToText.initialize();
    if (hasPermission) {
      setState(() => _isListening = true);
      _speechToText.listen(
        onResult: (result) {
          // "Apply Product Alone" optimization: Clean noise and map to controller
          if (result.finalResult) {
            final cleaned = _cleanVoiceText(result.recognizedWords);
            if (cleaned.isNotEmpty) {
              controller.text = cleaned;
            }
            _isListening = false;
            calculateTotal();
          }
        },
        listenFor: const Duration(seconds: 15),
        pauseFor: const Duration(seconds: 3),
        localeId: _speechInputLang,
      );
    }
  }

  void _showLanguageMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.language_rounded, color: Colors.indigo),
                const SizedBox(width: 10),
                LiveTranslatedText(
                  'Language & Keyboard',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            LiveTranslatedText(
              '1. Voice Input (Mic) Language:',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                        {'code': 'en-IN', 'name': 'English'},
                        {'code': 'hi-IN', 'name': 'Hindi / हिन्दी'},
                        {'code': 'te-IN', 'name': 'Telugu / తెలుగు'},
                        {'code': 'ta-IN', 'name': 'Tamil / தமிழ்'},
                        {'code': 'mr-IN', 'name': 'Marathi / मराठी'},
                      ]
                      .map(
                        (l) => ActionChip(
                          label: LiveTranslatedText(
                            l['name']?.toString() ?? '',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: _speechInputLang == l['code']
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                          ),
                          backgroundColor: _speechInputLang == l['code']
                              ? Colors.indigo
                              : Colors.grey[200],
                          side: _speechInputLang == l['code']
                              ? const BorderSide(color: Colors.indigo)
                              : BorderSide.none,
                          onPressed: () async {
                            final prefs = await SharedPreferences.getInstance();
                            final code = l['code']?.toString() ?? 'en-IN';
                            await prefs.setString('speech_input_lang', code);
                            setState(() => _speechInputLang = code);
                            if (ctx.mounted && Navigator.canPop(ctx)) {
                              Navigator.pop(ctx);
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: LiveTranslatedText(
                                    'Voice input set to ${l['name']?.toString() ?? ''}',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      )
                      .toList(),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Divider(),
            ),
            LiveTranslatedText(
              '2. How to Type in Your Language?',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: AppSpacing.paddingSm,
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.keyboard_alt_outlined,
                    color: Colors.blue,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LiveTranslatedText(
                      'To type in your local language (Hindi, Telugu, etc.), open your device keyboard, tap the 🌐 (Globe) icon or press and hold the Spacebar to add your language layout.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // â”€â”€ Payment mode â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  bool _isOnlinePayment = false; // false = cash/offline, true = online/UPI
  bool _paymentConfirmed = false; // only allow bill after this
  /// True only after the cashier explicitly overrides auto-detect.
  /// This is not UPI/SMS proof and must be stored as a manual audit mark.
  bool _cashierManualOverride = false;
  bool _posHighContrast = false;
  // Optimistic defaults so the permission prompt does not flash before the
  // initial notification/SMS permission checks complete.
  bool _hasNotifPermission = true;
  bool _hasSmsPermission = true;
  double _paidAmount = 0.0; // Actual amount received via UPI/Cash
  double _cashTendered = 0.0; // Cash given by customer for change calculation
  double? _pendingDetectedPaymentAmount;
  Uint8List? _paymentQrBytes; // QR image from SharedPreferences
  String? _upiId; // Textual UPI ID for dynamic QR
  String? _shopNameForDynamicQr; // Name for the VPA tag
  DateTime? _selectedDueDate; // Deadline for unpaid amount
  final TextEditingController _dueDateController = TextEditingController();
  bool _isVoiceProcessing =
      false; // Flag to prevent UI listeners from adding duplicate items during voice entry
  bool _borrowWaitingForCustomer = false;

  // Local product catalog keyed by barcode
  Map<String, Map<String, dynamic>> _localProducts = {};

  // Printer State
  final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  List<BluetoothDevice> _devices = [];
  BluetoothDevice? _selectedDevice;
  bool _connected = false;

  Future<void> _printBluetooth({
    required String billNumber,
    required List<Map<String, dynamic>> billItems,
    required double billTotal,
    required double gstPercent,
    String? customerName,
  }) async {
    // The bill preview uses "item"; the printer service uses "product_name".
    // Normalize the immutable preview snapshot so print shows actual products,
    // quantities, prices and per-item GST instead of generic "Item" rows.
    final isBillPreviewSnapshot = billItems.any(
      (item) => item.containsKey('item'),
    );
    final normalizedItems = billItems.map((item) {
      final qtyRaw = item['qty'] ?? item['quantity'] ?? 1;
      final qty = qtyRaw is num
          ? qtyRaw.toDouble()
          : (double.tryParse(qtyRaw.toString()) ?? 1.0);
      final priceRaw = item['price'] ?? item['unit_price'] ?? 0;
      final price = priceRaw is num
          ? priceRaw.toDouble()
          : (double.tryParse(priceRaw.toString()) ?? 0.0);
      final name =
          (item['product_name'] ??
                  item['item'] ??
                  item['itemName'] ??
                  item['name'] ??
                  'Item')
              .toString();
      final rawRate = item['gstPercent'] ?? item['gst_percent'] ?? item['gst'];
      final parsedRate = rawRate is num
          ? rawRate.toDouble()
          : double.tryParse(rawRate?.toString() ?? '');
      final itemRate = gstPercent <= 0 ? 0.0 : (parsedRate ?? gstPercent);
      return <String, dynamic>{
        ...item,
        'product_name': name,
        'qty': qty,
        'price': price,
        'gstPercent': itemRate,
      };
    }).toList();

    var previewTotal = 0.0;
    for (final item in normalizedItems) {
      final qty = (item['qty'] as num).toDouble();
      final price = (item['price'] as num).toDouble();
      final rate = (item['gstPercent'] as num).toDouble();
      previewTotal += qty * price;
      if (rate > 0) previewTotal += qty * price * rate / 100;
    }

    // The screenshot preview must print the same computed total as the paper.
    final totalToPrint = isBillPreviewSnapshot ? previewTotal : billTotal;
    await _printOrOpenPrinterSetup(
      billNumber: billNumber,
      customerName: (customerName ?? customerNameController.text).trim().isEmpty
          ? 'Cash Customer'
          : (customerName ?? customerNameController.text).trim(),
      items: normalizedItems,
      totalAmount: totalToPrint,
      gstPercent: gstPercent,
    );
  }

  // â”€â”€ Official Local & Global Dataset (GS1 / Regulatory Standard) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  final Map<String, Map<String, dynamic>> _globalProductDataset = {
    '8901030000001': {'name': 'Dove Soap 100g', 'price': '68', 'gst': '18'},
    '8901719114172': {
      'name': 'Lays Blue India Magic 50g',
      'price': '20',
      'gst': '12',
    },
    '8906002961019': {'name': 'Maggi Noodles 70g', 'price': '15', 'gst': '5'},
    '8901058849764': {'name': 'Pepsi 500ml', 'price': '42', 'gst': '12'},
    '8901491101831': {
      'name': 'Dettol Handwash 200ml',
      'price': '105',
      'gst': '18',
    },
    '8901207040084': {'name': 'Parle-G Biscuit 80g', 'price': '5', 'gst': '5'},
    '8901491501013': {
      'name': 'Maaza Mango Drink 600ml',
      'price': '45',
      'gst': '12',
    },
    '8901058000014': {'name': 'Horlicks 500g Jar', 'price': '255', 'gst': '18'},
    '8901063014112': {
      'name': 'Good Day Biscuit 100g',
      'price': '20',
      'gst': '5',
    },
    '8901088123456': {
      'name': 'Tata Tea Premium 250g',
      'price': '135',
      'gst': '5',
    },
    '8901088001159': {'name': 'Tata Salt 1kg', 'price': '28', 'gst': '5'},
    '8901262010014': {'name': 'Amul Butter 500g', 'price': '280', 'gst': '12'},
    '8901138511786': {
      'name': 'Colgate Strong Teeth 200g',
      'price': '128',
      'gst': '18',
    },
    '8901030353459': {
      'name': 'Lifebuoy Total 125g',
      'price': '40',
      'gst': '18',
    },
    '8901138834137': {
      'name': 'Pepsodent GermiCheck 150g',
      'price': '115',
      'gst': '18',
    },
    '8906002960104': {
      'name': 'Maggi Masala-Ae-Magic 6g',
      'price': '5',
      'gst': '5',
    },
    '8901063141153': {
      'name': 'Britannia Marie Gold 250g',
      'price': '35',
      'gst': '5',
    },
    '8901030869615': {'name': 'Ponds Powder 100g', 'price': '110', 'gst': '18'},
    '8901491361006': {'name': 'Vim Bar 200g', 'price': '18', 'gst': '18'},
    '8901058141311': {
      'name': 'Kissan Ketchup 1kg',
      'price': '165',
      'gst': '12',
    },
    '8901058004128': {'name': 'Red Label Tea 500g', 'price': '290', 'gst': '5'},
    '8901262020204': {'name': 'Amul Milk 500ml', 'price': '28', 'gst': '0'},
    '8901030138246': {'name': 'Lux Soap 100g', 'price': '45', 'gst': '18'},
    '8901030691230': {
      'name': 'Surf Excel Quick Wash 1kg',
      'price': '210',
      'gst': '18',
    },
    '8908000676008': {'name': 'Catch Salt-N-Pepper', 'price': '35', 'gst': '5'},
    '8901719114189': {
      'name': 'Kurkure Masala Munch 80g',
      'price': '30',
      'gst': '12',
    },
    '8901058000106': {
      'name': 'Bournvita Refill 500g',
      'price': '240',
      'gst': '18',
    },
    '8901138511779': {
      'name': 'Colgate MaxFresh 150g',
      'price': '98',
      'gst': '18',
    },
    '8901030563452': {
      'name': 'Bru Instant Coffee 100g',
      'price': '185',
      'gst': '12',
    },
  };

  String _currentCountry = 'Unknown';

  Future<void> _initSpeech() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _paymentSoundLang = prefs.getString('payment_sound_lang') ?? 'en-US';

      _speechEnabled = await _speechToText.initialize(
        onError: (val) {
          if (kDebugMode) debugPrint('Error: $val');
        },
        onStatus: (val) {
          if (kDebugMode) debugPrint('Status: $val');
        },
      );
      setState(() {});
    } catch (e) {
      if (kDebugMode) debugPrint('Speech init error: $e');
    }
  }

  void _stopListening() async {
    await _speechToText.stop();
    setState(() => _isListening = false);
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (mounted) {
      setState(() {
        _lastWords = result.recognizedWords;
        _voiceConfidence = result.confidence;
      });
    }

    if (result.finalResult) {
      if (result.confidence > 0.5) {
        _splitAndParseMultipleItems(result.recognizedWords);
      } else {
        // Low confidence, let user retry!
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const LiveTranslatedText(
                'Low confidence, please try again!',
              ),
              backgroundColor: Colors.orange.shade600,
            ),
          );
        }
      }
      _stopListening();
    }
  }

  /// 🚀 100-CRORE FEATURE: Multi-Item Voice Parser
  /// Handles: "2 kg sugar 60, 1 oil 150 aur 3 soap" → 3 bill rows in one breath
  void _splitAndParseMultipleItems(String fullText) async {
    if (fullText.trim().isEmpty) return;

    // Split on conjunctions, commas, and Indic danda
    final splitPattern = RegExp(
      r'(?:\s*(?:,|;|،|，|\||\u0964)\s*)|\s+(?:and|aur|phir|then|also|plus|तथा|और)\s+',
      caseSensitive: false,
    );

    final rawParts = fullText
        .split(splitPattern)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final segments = <String>[];
    for (final s in rawParts) {
      if (segments.isEmpty || segments.last.toLowerCase() != s.toLowerCase()) {
        segments.add(s);
      }
    }

    if (segments.length <= 1) {
      // Single item — use original logic
      _processVoiceCommand(fullText);
      return;
    }

    // Show a beautiful multi-item confirmation dialog
    if (!mounted) return;

    // Parse each segment to show preview
    final List<String> preview = segments
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.trim()}')
        .toList();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: AppSpacing.paddingXs,
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.mic_rounded,
                color: Color(0xFF6366F1),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LiveTranslatedText(
                '🎙️ AI Detected ${segments.length} Items',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LiveTranslatedText(
              'I heard:',
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: AppSpacing.xs),
            ...preview.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xFF10B981),
                      size: 18,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: LiveTranslatedText(
                        item,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: LiveTranslatedText(
                '✍️¨ All items will be auto-added to the bill!',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF4338CA),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: LiveTranslatedText(
              'RETRY',
              style: GoogleFonts.poppins(color: Colors.red),
            ),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
            label: LiveTranslatedText(
              'ADD ALL ${segments.length} ITEMS',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.input),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Process each segment with a small delay for UX
      for (int i = 0; i < segments.length; i++) {
        await Future.delayed(Duration(milliseconds: i * 150));
        _processVoiceCommand(segments[i]);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: AppSpacing.xs),
                LiveTranslatedText(
                  '✅ ${segments.length} items added by Voice AI!',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  bool _handleSpecialVoiceCommands(String command) {
    // Check for payment commands
    final paymentCommands = {
      r'\b(cash|naqad|nakad)\b': 'cash',
      r'\b(upi|online|phonepe|gpay|paytm|google pay|net banking)\b': 'online',
      r'\b(card|credit card|debit card|swipe)\b': 'card',
    };

    for (var entry in paymentCommands.entries) {
      if (RegExp(entry.key, caseSensitive: false).hasMatch(command)) {
        // Set payment mode
        setState(() {
          _isOnlinePayment = entry.value != 'cash';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              '🎯 Payment mode set to ${entry.value}!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return true;
      }
    }

    // Check for borrow/credit commands
    final borrowCommands = RegExp(
      r'\b(borrow|credit|udhar|haq|dena bad mein|baad mein)\b',
      caseSensitive: false,
    );
    if (borrowCommands.hasMatch(command)) {
      // Show borrow dialog
      WidgetsBinding.instance.addPostFrameCallback((_) {
        borrowSale();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: LiveTranslatedText('🎯 Borrow mode activated!'),
          backgroundColor: const Color(0xFF4338CA),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true;
    }

    // Check for generate bill command
    final billCommands = RegExp(
      r'\b(generate bill|create bill|save sale|finish sale|done|complete)\b',
      caseSensitive: false,
    );
    if (billCommands.hasMatch(command)) {
      // Generate bill
      WidgetsBinding.instance.addPostFrameCallback((_) {
        generateBill();
      });
      return true;
    }

    return false;
  }

  Future<void> _processVoiceCommand(String text) async {
    String command = text.toLowerCase().trim();
    if (command.isEmpty) return;

    // Normalize Romanized Indian speech, regional number words, and unit variants
    // before the existing sales parser interprets quantity/price/product.
    command = RomanIndianVoiceNormalizer.normalize(
      command,
      locale: _speechInputLang,
    );

    // Check for special voice commands first
    if (_handleSpecialVoiceCommands(command)) {
      return;
    }

    if (kDebugMode)
      debugPrint(
        '📡 Order-Independent Parser: $command (Confidence: $_voiceConfidence)',
      );

    double qty = 1.0;
    double price = 0.0;
    String itemName = '';
    String unitFound = '';

    // â”€â”€ 1. NUMERICAL MAPPING (Multi-lingual support) â”€â”€
    final Map<String, double> numberMap = {
      'half': 0.5,
      'pau': 0.25,
      'aadha': 0.5,
      'pauna': 0.75,
      'ek': 1,
      'do': 2,
      'theen': 3,
      'char': 4,
      'panch': 5,
      'che': 6,
      'saat': 7,
      'aath': 8,
      'nau': 9,
      'das': 10,
      'gyara': 11,
      'bara': 12,
      'bees': 20,
      'pachis': 25,
      'pachas': 50,
      'sau': 100,
      'hazar': 1000,
    };

    // â”€â”€ 2. UNIT EXTRACTION (Find number closest to the unit) â”€â”€
    final RegExp unitRegex = RegExp(
      r'\b(kg|kilogram|kilo|g|gram|ltr|liter|litre|ml|milliliter|pk|pkt|packet|packets|units|pieces|pcs|dozen|dz)\b',
      caseSensitive: false,
    );
    final List<RegExpMatch> unitMatches = unitRegex
        .allMatches(command)
        .toList();

    if (unitMatches.isNotEmpty) {
      final unitMatch = unitMatches.first;
      unitFound = unitMatch.group(1) ?? '';

      // Look for number BEFORE or AFTER the unit (e.g., "1kg" or "kilo 1")
      final RegExp nearNumRegex = RegExp(r'(\d+(?:\.\d+)?)');
      int start = (unitMatch.start - 8).clamp(0, command.length);
      int end = (unitMatch.end + 8).clamp(0, command.length);
      String textNearUnit = command.substring(start, end);

      final numInContext = nearNumRegex.firstMatch(textNearUnit);
      if (numInContext != null) {
        final numStr = numInContext.group(1) ?? '';
        qty = double.tryParse(numStr) ?? 1.0;
        command = command.replaceFirst(numStr, ' ');
        command = command.replaceFirst(unitFound, ' ');
      }
    }

    // â”€â”€ 3. PRICE EXTRACTION (Find remaining standalone numbers) â”€â”€
    // First strip currency words so they don't pollute item name
    // e.g. "tomato 100 rupees" → strip "rupees" → price=100, item=tomato
    final RegExp currencyWords = RegExp(
      r'\b(rupees?|rupaiye?|rupaya?|rs\.?|inr|paise?|bucks?)\b|(?:^|[\s,;])(?:रुपये|रुपया)(?=$|[\s,;])',
      caseSensitive: false,
    );
    command = command.replaceAll(currencyWords, ' ');

    final RegExp priceRegex = RegExp(r'\b(\d+(?:\.\d+)?)\b');
    final List<RegExpMatch> pMatches = priceRegex.allMatches(command).toList();
    if (pMatches.isNotEmpty) {
      // Take the largest/last number as price
      final priceStr = pMatches.last.group(1) ?? '';
      price = double.tryParse(priceStr) ?? 0.0;
      command = command.replaceFirst(priceStr, ' ');
    }

    // â”€â”€ 4. MULTI-LINGUAL NUMERIC FALLBACK (ek, do, etc) â”€â”€
    for (var entry in numberMap.entries) {
      if (command.contains(entry.key)) {
        if (qty == 1.0) qty = entry.value;
        command = command.replaceFirst(entry.key, ' ');
      }
    }

    // â”€â”€ 5. ITEM NAME EXTRACTION (Remaining Text) â”€â”€
    // Strip filler / stop words
    final stopWords = [
      'add',
      'extra',
      'plus',
      'please',
      'give',
      'me',
      'i',
      'want',
      'aur',
      'karo',
      'chahiye',
      'daalo',
      'ka',
      'ko',
      'hi',
      'ke',
      'wala',
      'wali',
      'dena',
      'lena',
      'dedo',
      'lagao',
      'worth',
      'ka',
      'ki',
      'price',
      'cost',
      'rate',
    ];
    for (var word in stopWords) {
      command = command.replaceAll(
        RegExp(r'\b' + word + r'\b', caseSensitive: false),
        ' ',
      );
    }

    itemName = command.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (itemName.isEmpty) return;

    if (kDebugMode)
      debugPrint(
        '🎯 Parsed: Item="$itemName", Qty=$qty $unitFound, Price=₹$price',
      );

    // â”€â”€ 🎯 6. FUZZY MATCH & SUBMIT 🎯 â”€â”€
    Map<String, dynamic>? bestMatch;
    double bestScore = 0.0;

    // Reuse the catalog loaded at screen startup rather than reading the
    // backend and local database for every spoken phrase. This removes repeated
    // disk/network latency from the hot billing path.
    await _productCatalogLoadFuture;
    final List<Map<String, dynamic>> allCatalog = _knownProducts
        .map((raw) {
          final name =
              (raw['product_name'] ??
                      raw['name'] ??
                      raw['itemName'] ??
                      raw['product'] ??
                      '')
                  .toString()
                  .trim();
          final productPrice =
              raw['price'] ?? raw['unit_price'] ?? raw['selling_price'] ?? 0;
          final gst =
              raw['gst_percent'] ?? raw['gst'] ?? raw['tax_percent'] ?? 18;
          return <String, dynamic>{
            ...raw,
            'product_name': name,
            'name': name,
            'id': (raw['id'] ?? raw['product_id'] ?? raw['backend_id'] ?? '')
                .toString(),
            'price': productPrice,
            'unit_price': productPrice,
            'gst_percent': gst,
            'gst': gst,
            'barcode': raw['barcode'] ?? raw['sku'] ?? '',
            'current_stock':
                raw['current_stock'] ?? raw['stock'] ?? raw['stock_quantity'],
          };
        })
        .where(
          (product) =>
              product['source'] != 'Sales History' &&
              (product['product_name'] ?? '').toString().trim().isNotEmpty,
        )
        .toList(growable: false);

    for (final product in allCatalog) {
      final pName = product['product_name'].toString().toLowerCase();
      final score = _calculateSimilarity(itemName.toLowerCase(), pName);
      if (score > bestScore) {
        bestScore = score;
        bestMatch = product;
      }
    }

    final finalPrice = price > 0
        ? price
        : double.tryParse(
                (bestMatch?['price'] ??
                        bestMatch?['unit_price'] ??
                        bestMatch?['selling_price'] ??
                        '0')
                    .toString(),
              ) ??
              0.0;
    final finalGst =
        double.tryParse(
          (bestMatch?['gst_percent'] ??
                  bestMatch?['gst'] ??
                  bestMatch?['tax_percent'] ??
                  '18')
              .toString(),
        ) ??
        18.0;

    if (bestMatch != null && bestScore > 0.75) {
      // HIGH CONFIDENCE: Add immediately
      _addVoiceItem(
        bestMatch['product_name']?.toString() ??
            bestMatch['name']?.toString() ??
            itemName,
        qty,
        providedPrice: finalPrice,
        providedGst: finalGst,
        providedBarcode:
            bestMatch['barcode']?.toString() ??
            bestMatch['sku']?.toString() ??
            '',
        stockTracked: true,
      );
    } else if (bestMatch != null && bestScore > 0.35) {
      // MEDIUM CONFIDENCE: Ask user
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          title: Row(
            children: [
              const Icon(Icons.psychology_outlined, color: Color(0xFF6366F1)),
              const SizedBox(width: 10),
              const LiveTranslatedText('AI Suggestion'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LiveTranslatedText(
                'I heard "$text"',
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              LiveTranslatedText(
                'Did you mean:',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiveTranslatedText(
                      bestMatch?['product_name']?.toString() ??
                          bestMatch?['name']?.toString() ??
                          itemName,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF4338CA),
                      ),
                    ),
                    LiveTranslatedText(
                      'Qty: $qty $unitFound | Price: ₹$finalPrice',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFF6366F1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const LiveTranslatedText('NO, TRY AGAIN'),
            ),
            TextButton(
              onPressed: () {
                // A fuzzy suggestion is not authoritative. Let the cashier
                // bill the spoken item as a custom line instead of silently
                // changing it to a similarly named inventory product.
                _addVoiceItem(
                  itemName,
                  qty,
                  providedPrice: price > 0 ? price : null,
                  stockTracked: false,
                );
                Navigator.pop(ctx);
              },
              child: const LiveTranslatedText('ADD AS NEW ITEM'),
            ),
            ElevatedButton(
              onPressed: () {
                _addVoiceItem(
                  bestMatch?['product_name']?.toString() ??
                      bestMatch?['name']?.toString() ??
                      itemName,
                  qty,
                  providedPrice: finalPrice,
                  providedGst: finalGst,
                  providedBarcode:
                      bestMatch?['barcode']?.toString() ??
                      bestMatch?['sku']?.toString() ??
                      '',
                  stockTracked: true,
                );
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
              ),
              child: const LiveTranslatedText('YES, ADD'),
            ),
          ],
        ),
      );
    } else {
      // LOW CONFIDENCE: Treat the spoken name as custom. A weak catalog
      // similarity must never supply another product's price or stock identity.
      _addVoiceItem(
        itemName,
        qty,
        providedPrice: price > 0 ? price : null,
        stockTracked: false,
      );
    }
  }

  void _addVoiceItem(
    String name,
    double qty, {
    double? providedPrice,
    double? providedGst,
    String? providedBarcode,
    bool? stockTracked,
  }) {
    if (!mounted || name.trim().isEmpty || !qty.isFinite || qty <= 0) return;
    final shouldCheckStock =
        stockTracked ?? (providedBarcode?.trim().isNotEmpty ?? false);

    setState(() {
      _isVoiceProcessing = true;

      final normalizedName = name.trim().toLowerCase();
      final incomingPrice = providedPrice ?? 0.0;
      final incomingBarcode = (providedBarcode ?? '').trim();

      String formatMoney(double value) {
        final rounded = double.parse(value.toStringAsFixed(2));
        return rounded == rounded.roundToDouble()
            ? rounded.toStringAsFixed(0)
            : rounded.toStringAsFixed(2);
      }

      // Same product + compatible price = one bill line. Merge quantity instead
      // of creating a second identical row. A barcode match alone must never
      // merge lines billed at different prices, and a missing price must not be
      // treated as "same price" — otherwise "2 kg rice" + "1 kg rice ₹50"
      // collapses into 3 kg @ ₹50.
      int existingIdx = -1;
      for (int i = 0; i < entries.length; i++) {
        final rowName = entries[i]['item']?.text.trim().toLowerCase() ?? '';
        if (rowName.isEmpty || rowName != normalizedName) continue;

        final rowPrice =
            double.tryParse(entries[i]['price']?.text.trim() ?? '') ?? 0.0;

        final bool pricesCompatible;
        if (incomingPrice > 0 && rowPrice > 0) {
          pricesCompatible = (rowPrice - incomingPrice).abs() < 0.01;
        } else if (incomingPrice <= 0 && rowPrice > 0) {
          // An unpriced voice line joins the priced row for the same product.
          pricesCompatible = true;
        } else {
          // Priced line vs unpriced row, or both unpriced-but-different intent:
          // keep separate rows so each keeps its own price review.
          pricesCompatible = incomingPrice <= 0 && rowPrice <= 0;
        }

        if (pricesCompatible) {
          existingIdx = i;
          break;
        }
      }

      if (existingIdx >= 0) {
        final currentQty =
            double.tryParse(entries[existingIdx]['qty']?.text.trim() ?? '') ??
            0.0;
        final mergedQty = currentQty + qty;
        entries[existingIdx]['qty']?.text = mergedQty % 1 == 0
            ? mergedQty.toInt().toString()
            : mergedQty.toString();

        if ((entries[existingIdx]['price']?.text.trim().isEmpty ?? true) &&
            incomingPrice > 0) {
          entries[existingIdx]['price']?.text = formatMoney(incomingPrice);
        }
        if (providedGst != null && entries[existingIdx]['gst'] != null) {
          entries[existingIdx]['gst']!.text = providedGst.toStringAsFixed(0);
        }
        if (incomingBarcode.isNotEmpty &&
            entries[existingIdx]['barcode'] != null) {
          entries[existingIdx]['barcode']!.text = incomingBarcode;
        }
      } else {
        int targetIdx = -1;
        for (int i = 0; i < entries.length; i++) {
          if ((entries[i]['item']?.text.isEmpty ?? true) &&
              (entries[i]['price']?.text.isEmpty ?? true)) {
            targetIdx = i;
            break;
          }
        }

        if (targetIdx == -1) {
          addEntry();
          targetIdx = entries.length - 1;
        }

        entries[targetIdx]['item']?.text = name.trim();
        entries[targetIdx]['qty']?.text = qty % 1 == 0
            ? qty.toInt().toString()
            : qty.toString();

        entries[targetIdx]['price']?.text = incomingPrice > 0
            ? formatMoney(incomingPrice)
            : '';

        if (providedGst != null && entries[targetIdx]['gst'] != null) {
          entries[targetIdx]['gst']!.text = providedGst.toStringAsFixed(0);
        }
        if (incomingBarcode.isNotEmpty &&
            entries[targetIdx]['barcode'] != null) {
          entries[targetIdx]['barcode']!.text = incomingBarcode;
        }
      }

      calculateTotal();
    });

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _isVoiceProcessing = false);
    });

    // Only query stock status for a real inventory item. A custom line
    // should not trigger another catalog read in the background.
    if (shouldCheckStock) {
      InventoryManagementService.checkStockRealtime(name).then((data) {
        if (data != null &&
            (data['isLow'] == true || (data['stock'] as num) <= 2) &&
            mounted) {
          final stockQty = (data['stock'] as num).toInt();
          final pName = data['productName'];
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.orange[800],
              content: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.white),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: LiveTranslatedText(
                      '⚠️ LOW STOCK: $pName (Only $stockQty left)',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.input),
              ),
            ),
          );
        }
      });
    }
  }

  void _showQuickAddCustomer() {
    final nameC = TextEditingController();
    final phoneC = TextEditingController(text: customerPhoneController.text);
    final addressC = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        bool isSaving = false;

        Future<void> saveCustomer(
          void Function(void Function()) setDialogState,
        ) async {
          if (isSaving) return;

          final rawPhone = phoneC.text.trim();
          final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
          final normalizedPhone = digits.startsWith('91') && digits.length == 12
              ? digits.substring(2)
              : digits;

          if (normalizedPhone.length != 10 ||
              !RegExp(r'^[6-9][0-9]{9}$').hasMatch(normalizedPhone)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: LiveTranslatedText(
                  '⚠️ Enter a valid 10-digit Indian mobile number',
                ),
                backgroundColor: Color(0xFFEF4444),
              ),
            );
            return;
          }

          setDialogState(() => isSaving = true);

          try {
            final List<dynamic> customers =
                await LocalStorageService.loadLocalCustomers();

            // If name is empty, use 'Customer'.
            final finalName = nameC.text.trim().isEmpty
                ? 'Customer'
                : nameC.text.trim();

            customers.add({
              'name': finalName,
              'phone': normalizedPhone,
              'address': addressC.text.trim(),
              'joining_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
            });
            await LocalStorageService.saveLocalCustomers(customers);

            // Sync to backend, with offline fallback and retry queue.
            try {
              await _saveCustomerToBackend(
                nameC.text.trim(),
                normalizedPhone,
                addressC.text.trim(),
              );
            } catch (e) {
              await _queueOfflineAction('save_customer', {
                'name': finalName,
                'phone': normalizedPhone,
                'address': addressC.text.trim(),
              });
              if (kDebugMode) {
                debugPrint(
                  '⚠️ Customer backend sync failed, queued for retry: $e',
                );
              }
            }

            if (!mounted || !ctx.mounted) return;

            final wasBorrowRequest = _borrowWaitingForCustomer;
            setState(() {
              customerNameController.text = finalName;
              customerPhoneController.text = normalizedPhone;
              _currentCustomerAddress = addressC.text.trim();
              _loadLocalCustomers();
              _borrowWaitingForCustomer = wasBorrowRequest;
            });

            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: LiveTranslatedText(
                  wasBorrowRequest
                      ? '✅ Customer added. Preparing borrow…'
                      : '✅ Customer added!',
                ),
                backgroundColor: const Color(0xFF10B981),
                duration: const Duration(seconds: 4),
              ),
            );

            if (wasBorrowRequest && mounted) {
              await Future<void>.delayed(const Duration(milliseconds: 180));
              if (mounted) {
                await borrowSale();
              }
            }
          } catch (e) {
            if (ctx.mounted) {
              setDialogState(() => isSaving = false);
            }
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: LiveTranslatedText('❌ Could not add customer: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        }

        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final fieldEnabled = !isSaving;

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: LiveTranslatedText(
                      'New Customer',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF4F46E5),
                      ),
                    ),
                  ),
                  if (isSaving)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                ],
              ),
              content: Stack(
                children: [
                  AbsorbPointer(
                    absorbing: isSaving,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: nameC,
                            enabled: fieldEnabled,
                            decoration: InputDecoration(
                              label: LiveTranslatedText('Name *'),
                              prefixIcon: const Icon(
                                Icons.person,
                                color: Color(0xFF4F46E5),
                              ),
                              suffixIcon: GuidedFieldControls(
                                step: 'inputField',
                                controller: nameC,
                                languageCode: context
                                    .read<LanguageProvider>()
                                    .locale
                                    .languageCode,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.input,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: phoneC,
                            enabled: fieldEnabled,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              label: LiveTranslatedText('Phone *'),
                              prefixIcon: const Icon(
                                Icons.phone,
                                color: Color(0xFF4F46E5),
                              ),
                              suffixIcon: GuidedFieldControls(
                                step: 'inputField',
                                controller: phoneC,
                                languageCode: context
                                    .read<LanguageProvider>()
                                    .locale
                                    .languageCode,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.input,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: addressC,
                            enabled: fieldEnabled,
                            maxLines: 2,
                            decoration: InputDecoration(
                              label: LiveTranslatedText('Address'),
                              prefixIcon: const Icon(
                                Icons.location_on,
                                color: Color(0xFF4F46E5),
                              ),
                              suffixIcon: GuidedFieldControls(
                                step: 'inputField',
                                controller: addressC,
                                languageCode: context
                                    .read<LanguageProvider>()
                                    .locale
                                    .languageCode,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.input,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Divider(
                            height: 24,
                            thickness: 1,
                            color: AppColors.border,
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                  if (isSaving)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(AppRadii.input),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF4F46E5,
                                  ).withValues(alpha: 0.10),
                                  shape: BoxShape.circle,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Color(0xFF4F46E5),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              LiveTranslatedText(
                                'Adding customer…',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF374151),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const LiveTranslatedText('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(108, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                  ),
                  onPressed: isSaving
                      ? null
                      : () => saveCustomer(setDialogState),
                  child: isSaving
                      ? const SizedBox(
                          width: 21,
                          height: 21,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const LiveTranslatedText(
                          'Add',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // â”€â”€ Barcode / QR scan â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _scanProductCode() async {
    final result = await Navigator.pushNamed(context, '/qr-scanner');
    if (result == null) return;

    if (result is String) {
      final code = result.trim();
      if (code.isNotEmpty) {
        await _handleScannedBarcode(code);
      }
    } else if (result is List<String>) {
      for (final code in result) {
        final c = code.trim();
        if (c.isNotEmpty) {
          await _handleScannedBarcode(c);
        }
      }
    }
  }

  SnackBar _styledSnackBar(String msg, {bool isError = false}) => SnackBar(
    content: LiveTranslatedText(
      msg,
      style: GoogleFonts.poppins(fontSize: 13, color: Colors.black),
    ),
    backgroundColor: isError
        ? const Color(0xFFEF4444)
        : const Color(0xFF10B981),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.input),
    ),
    margin: AppSpacing.paddingSm,
  );

  List<Map<String, dynamic>> _knownProducts = [];
  String? _draftSaleId;
  List<Map<String, dynamic>> _knownCustomers = [];
  Future<void>? _productCatalogLoadFuture;

  String _normalizeBarcode(String value) {
    return value.trim().replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  }

  /// Convert any inventory/cache record into the stable shape consumed by
  /// barcode billing. Inventory writes use product_name/unit_price while
  /// older sales caches often use name/price, so returning the raw record
  /// here can produce "Added null from your catalog" even when the barcode
  /// itself matched correctly.
  Map<String, dynamic> _canonicalBarcodeProduct(
    Map<String, dynamic> raw, {
    String? fallbackBarcode,
  }) {
    final rawBarcode =
        raw['barcode'] ??
        raw['sku'] ??
        raw['barcode_number'] ??
        raw['product_code'] ??
        fallbackBarcode ??
        '';

    final normalizedBarcode = _normalizeBarcode(rawBarcode.toString());
    final rawName = raw['name'] ?? raw['product_name'] ?? raw['product'];
    final rawPrice =
        raw['price'] ?? raw['unit_price'] ?? raw['selling_price'] ?? 0;
    final rawGst = raw['gst'] ?? raw['gst_percent'] ?? raw['tax_percent'] ?? 18;

    return <String, dynamic>{
      ...raw,
      'id': (raw['id'] ?? raw['product_id'] ?? raw['backend_id'] ?? '')
          .toString(),
      'name': rawName?.toString().trim() ?? '',
      'price': rawPrice.toString(),
      'gst': rawGst.toString(),
      'barcode': normalizedBarcode,
      'sku': (raw['sku'] ?? normalizedBarcode).toString(),
    };
  }

  Map<String, dynamic>? _barcodeCatalogLookup(String barcode) {
    final normalized = _normalizeBarcode(barcode);
    if (normalized.isEmpty) return null;

    // Fast path: normalized key.
    final direct = _localProducts[normalized];
    if (direct != null) {
      return _canonicalBarcodeProduct(
        Map<String, dynamic>.from(direct),
        fallbackBarcode: normalized,
      );
    }

    // Backward-compatible scan of legacy cache keys/values.
    for (final entry in _localProducts.entries) {
      final value = entry.value;
      if (value is! Map) continue;

      final candidates = <dynamic>[
        entry.key,
        value['barcode'],
        value['sku'],
        value['barcode_number'],
        value['product_code'],
      ];

      if (candidates.any(
        (candidate) =>
            _normalizeBarcode(candidate?.toString() ?? '') == normalized,
      )) {
        return _canonicalBarcodeProduct(
          Map<String, dynamic>.from(value),
          fallbackBarcode: normalized,
        );
      }
    }

    return null;
  }

  Future<void> _loadLocalProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> known = [];

    // Load backend products first
    try {
      final backendProds = await LocalStorageService.loadBackendProducts();
      for (var p in backendProds) {
        final rawBarcode =
            p['barcode'] ??
            p['sku'] ??
            p['barcode_number'] ??
            p['product_code'] ??
            '';
        final pBarcode = _normalizeBarcode(rawBarcode.toString());
        final pData = {
          'id': (p['id'] ?? p['product_id'] ?? p['backend_id'] ?? '')
              .toString(),
          'product_name': p['product_name'] ?? p['name'] ?? '',
          'name': p['product_name'] ?? p['name'] ?? '',
          'price': (p['price'] ?? p['unit_price'] ?? p['selling_price'] ?? '0')
              .toString(),
          'unit_price':
              (p['unit_price'] ?? p['price'] ?? p['selling_price'] ?? '0')
                  .toString(),
          'gst': (p['gst_percent'] ?? p['gst'] ?? p['tax_percent'] ?? '18')
              .toString(),
          'gst_percent':
              (p['gst_percent'] ?? p['gst'] ?? p['tax_percent'] ?? '18')
                  .toString(),
          'barcode': pBarcode,
          'sku': p['sku']?.toString() ?? pBarcode,
          'current_stock':
              p['current_stock'] ?? p['stock'] ?? p['stock_quantity'],
          'stock': p['stock'] ?? p['current_stock'] ?? p['stock_quantity'],
          'min_stock': p['min_stock'] ?? p['minimum_stock'] ?? 0,
          'category': p['category'] ?? p['category_name'] ?? '',
          'source': 'Backend Catalog',
        };
        known.add(pData);

        // The backend contract calls the barcode/SKU "sku". Index it under
        // the normalized value so a hardware scan can match it instantly.
        if (pBarcode.isNotEmpty) {
          _localProducts[pBarcode] = pData;
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error loading backend products: $e');
    }

    // Load local products
    try {
      final localMap = await LocalStorageService.loadLocalProducts();
      final legacyPriceLearningKeys = localMap.entries
          .where(
            (entry) =>
                entry.value is Map &&
                InventoryStockHelper.isLegacySalesPriceLearningProduct(
                  Map<String, dynamic>.from(entry.value as Map),
                ),
          )
          .map((entry) => entry.key)
          .toList(growable: false);
      for (final key in legacyPriceLearningKeys) {
        await SyncQueueManager.removeByBusinessIdentifier(
          'create_local_product',
          {'operation_id': 'PRODUCT_CREATE_$key'},
        );
        localMap.remove(key);
      }
      if (legacyPriceLearningKeys.isNotEmpty) {
        await LocalStorageService.saveLocalProducts(localMap);
      }

      // Merge local cache on top of the backend catalog instead of replacing
      // it. Replacing here used to erase backend barcode entries that were
      // loaded a few lines earlier.
      final mergedProducts = <String, Map<String, dynamic>>{};
      for (final entry in _localProducts.entries) {
        mergedProducts[_normalizeBarcode(entry.key)] =
            Map<String, dynamic>.from(entry.value);
      }
      for (final entry in localMap.entries) {
        final value = _canonicalBarcodeProduct(
          Map<String, dynamic>.from(entry.value),
          fallbackBarcode: entry.key.toString(),
        );
        final barcode = _normalizeBarcode(value['barcode']?.toString() ?? '');
        final key = barcode.isNotEmpty ? barcode : entry.key.toString();
        mergedProducts[key] = CatalogWorkingSet.forBilling(value);
      }

      _localProducts = mergedProducts;
      known.addAll(
        localMap.values.map(
          (v) => CatalogWorkingSet.forBilling(<String, dynamic>{
            ...Map<String, dynamic>.from(v),
            'source': 'Local Catalog',
          }),
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Error loading local products: $e');
    }

    // Seed autocomplete from a bounded tail of sales history. Current stock
    // products and barcode entries above remain authoritative; history only
    // contributes lightweight name suggestions for older/unregistered items.
    try {
      final history = await LocalStorageService.loadRecentSalesForAutocomplete(
        limit: 300,
      );
      final Set<String> seenNames = known
          .map((e) => e['name'].toString().toLowerCase().trim())
          .toSet();
      const maxHistorySuggestions = 800;
      var historySuggestions = 0;

      // The persisted ledger appends new sales, so examine recent records first.
      for (final sale in history.reversed) {
        if (historySuggestions >= maxHistorySuggestions) break;
        if (sale is! Map) continue;
        final rawItems = sale['items'];
        if (rawItems is! List) continue;

        for (final item in rawItems.reversed) {
          if (historySuggestions >= maxHistorySuggestions) break;
          if (item is! Map) continue;

          var rawName = item['item']?.toString() ?? '';
          if (rawName.isEmpty) continue;
          if (rawName.contains('_')) {
            rawName = rawName.substring(0, rawName.lastIndexOf('_'));
          }
          final nameLower = rawName.toLowerCase().trim();
          if (nameLower.isEmpty || !seenNames.add(nameLower)) continue;

          known.add({
            'name': rawName,
            'price': item['price']?.toString() ?? '0',
            'gst': item['gst_percent']?.toString() ?? '18',
            'barcode': item['barcode'] ?? '',
            // Historical items remain autocomplete-only, never stock-bearing.
            'source': 'Sales History',
          });
          historySuggestions++;
        }
      }
    } catch (_) {}

    if (mounted) setState(() => _knownProducts = known);
  }

  Future<void> _loadLocalCustomers() async {
    final List<Map<String, dynamic>> known = [];

    try {
      final List<dynamic> customers =
          await LocalStorageService.loadLocalCustomers();
      for (var c in customers) {
        known.add({
          'name': c['name'] ?? '',
          'phone': c['phone'] ?? '',
          'email': c['email'] ?? '',
          'address': c['address'] ?? '',
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error loading local customers: $e');
    }

    if (mounted) setState(() => _knownCustomers = known);
  }

  // â”€â”€ Smart Price Learning (USER IDEA) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  String _getDefaultGst(String name) {
    if (name.isEmpty) return '18';
    final n = name.toLowerCase();
    // Food items -> 5%
    if (n.contains('milk') ||
        n.contains('bread') ||
        n.contains('tea') ||
        n.contains('salt') ||
        n.contains('apple') ||
        n.contains('rice') ||
        n.contains('dal') ||
        n.contains('veggie') ||
        n.contains('fruit') ||
        n.contains('atta') ||
        n.contains('noodle')) {
      return '5';
    }
    // Packaged snacks -> 12%
    if (n.contains('lays') ||
        n.contains('kurkure') ||
        n.contains('pepsi') ||
        n.contains('snack') ||
        n.contains('drink') ||
        n.contains('juice') ||
        n.contains('biscuit') ||
        n.contains('ketchup') ||
        n.contains('butter')) {
      return '12';
    }
    // Personal care & Household -> 18% (Default)
    return '18';
  }

  /// Calculates semantic similarity between two strings using Dice coefficient on bigrams
  /// Returns a score from 0.0 to 1.0
  double _calculateBigramSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    String t1 = s1.toLowerCase().trim();
    String t2 = s2.toLowerCase().trim();
    if (t1 == t2) return 1.0;
    if (t1.length < 2 || t2.length < 2) return 0.0;

    Set<String> getBigrams(String str) {
      final bigrams = <String>{};
      for (int i = 0; i < str.length - 1; i++) {
        bigrams.add(str.substring(i, i + 2));
      }
      return bigrams;
    }

    final b1 = getBigrams(t1);
    final b2 = getBigrams(t2);
    if (b1.isEmpty || b2.isEmpty) return 0.0;

    final intersection = b1.intersection(b2).length;
    return (2.0 * intersection) / (b1.length + b2.length);
  }

  // â”€â”€ Search History for Prices (USER IDEA - Name_Barcode Logic) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Future<Map<String, dynamic>?> _searchPriceInHistory(String barcode) async {
    final prefs = await SharedPreferences.getInstance();
    final _scopeEmail2 = prefs.getString('email') ?? 'default';
    final historyRaw =
        prefs.getString('all_sales_$_scopeEmail2') ??
        prefs.getString('all_sales');
    if (historyRaw == null) return null;

    try {
      final List<dynamic> allSales = json.decode(historyRaw);

      final List<double> prices = [];
      String? lastCleanName;
      String? lastGst;

      // Walk from newest to oldest; compute a stable average price.
      for (var sale in allSales.reversed) {
        final List<dynamic> items = sale['items'] ?? [];
        for (var item in items) {
          final String itemId = (item['product_id'] ?? item['barcode'] ?? '')
              .toString()
              .trim();
          final String rawItemName =
              (item['product_name'] ?? item['item'] ?? '').toString().trim();
          final String itemPrice = (item['price'] ?? '0').toString();
          final String itemGst = (item['gst_percent'] ?? item['gst'] ?? '18')
              .toString();

          final normalizedItemId = _normalizeBarcode(itemId);
          final normalizedBarcode = _normalizeBarcode(barcode);
          bool match = normalizedItemId == normalizedBarcode;

          // Legacy Fallback: check if barcode was embedded in the item name
          String itemName = rawItemName;
          if (!match && itemName.isNotEmpty) {
            if (itemName == barcode ||
                itemName.endsWith('_$barcode') ||
                _normalizeBarcode(itemName) == normalizedBarcode) {
              match = true;
            }
          }

          if (!match) continue;

          final double? p = double.tryParse(itemPrice);
          if (p == null || p <= 0) continue;

          String cleanName = itemName;
          if (cleanName.endsWith('_$barcode')) {
            cleanName = cleanName
                .substring(0, cleanName.length - barcode.length - 1)
                .trim();
          }
          if (cleanName.isEmpty) cleanName = 'Product $barcode';

          prices.add(p);
          lastCleanName = cleanName; // newest match name
          lastGst = itemGst;
        }
      }

      if (prices.isEmpty) return null;
      final avg = prices.reduce((a, b) => a + b) / prices.length;

      return {
        'name': lastCleanName ?? 'Product $barcode',
        'price': avg.toStringAsFixed(2),
        'gst': lastGst ?? '18',
        'barcode': barcode,
        'source': 'Sales History (Avg)',
      };
    } catch (e) {
      if (kDebugMode) debugPrint('History search error: $e');
    }
    return null;
  }

  Future<void> _handleScannedBarcode(String code) async {
    final normalizedCode = _normalizeBarcode(code);
    if (normalizedCode.isEmpty) return;

    // 🛑 BARCODE DEBOUNCE (300ms)
    final now = DateTime.now();
    if (_lastScanTime != null &&
        now.difference(_lastScanTime!).inMilliseconds < 300) {
      if (kDebugMode) debugPrint('â© Scanned too fast, ignoring...');
      return;
    }
    _lastScanTime = now;

    // ✨ VISUAL FEEDBACK: Green flash animation
    setState(() => _scanFlashOpacity = 1.0);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _scanFlashOpacity = 0.0);
    });

    // The scanner page plays the short POS-style beep at the instant the
    // barcode is detected. Do not speak "OK" here and do not play a second
    // click sound.
    HapticFeedback.mediumImpact();

    // 1. Check Local catalog FIRST (Direct match from shopkeeper's catalog)
    final local = _barcodeCatalogLookup(normalizedCode);
    if (local != null) {
      _applyProductToBill(local);
      ScaffoldMessenger.of(context).showSnackBar(
        _styledSnackBar('Added ${local['name']} from your catalog'),
      );
      return;
    }

    // 2. Check Historical Sales Data (From this shopkeeper's previous sales)
    final historicalPrice = await _searchPriceInHistory(normalizedCode);
    if (historicalPrice != null &&
        double.tryParse(historicalPrice['price']?.toString() ?? '0') != null &&
        double.parse(historicalPrice['price'].toString()) > 0) {
      _applyProductToBill(historicalPrice);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(_styledSnackBar('Product found in your Sales History'));
      return;
    }

    // 3. Not in inventory/history -> resolve the real retail product online.
    // This is intentionally independent of the shop's local inventory.
    final onlineProduct = await _lookupProductOnline(normalizedCode);

    if (onlineProduct != null &&
        (onlineProduct['name'] ?? '').toString().trim().isNotEmpty) {
      _applyProductToBill(onlineProduct);

      final onlinePrice =
          double.tryParse(onlineProduct['price']?.toString() ?? '0') ?? 0;
      final priceText = onlinePrice > 0
          ? ' • reference price ₹' + onlinePrice.toStringAsFixed(0)
          : ' • set your shop price';

      ScaffoldMessenger.of(context).showSnackBar(
        _styledSnackBar(
          'Online match: ' + onlineProduct['name'].toString() + priceText,
        ),
      );
      return;
    }

    // 4. No trusted online match -> leave the row ready for manual entry.
    final emptyProduct = {
      'name': '',
      'price': '0',
      'barcode': normalizedCode,
      'source': 'Manual Entry',
    };

    _applyProductToBill(emptyProduct);
    ScaffoldMessenger.of(context).showSnackBar(
      _styledSnackBar(
        'Barcode detected, but no trusted catalog match was found. Enter the product manually.',
        isError: true,
      ),
    );
  }

  Future<Map<String, dynamic>?> _lookupProductOnline(String barcode) async {
    try {
      final response = await ApiClient.getJson(
        '/api/inventory/barcode-lookup?barcode=' + barcode,
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        if (kDebugMode) {
          debugPrint(
            'Online barcode lookup failed: ' +
                response.statusCode.toString() +
                ' ' +
                response.body,
          );
        }
        return null;
      }

      final data = json.decode(response.body);
      if (data is! Map || data['found'] != true) return null;

      final rawPrice = data['online_price'];
      final onlinePrice = double.tryParse('${rawPrice ?? ''}') ?? 0;

      return {
        'name': data['name']?.toString().trim() ?? '',
        'price': onlinePrice > 0 ? onlinePrice.toStringAsFixed(2) : '0',
        'gst': _getDefaultGst(data['name']?.toString() ?? ''),
        'barcode': data['barcode']?.toString() ?? barcode,
        'brand': data['brand']?.toString() ?? '',
        'model': data['model']?.toString() ?? '',
        'category': data['category']?.toString() ?? '',
        'description': data['description']?.toString() ?? '',
        'image_url': data['image_url']?.toString() ?? '',
        'price_source': data['price_source']?.toString() ?? '',
        'source': 'Verified Online Catalog',
        'region': barcode.startsWith('890') ? 'India' : 'Global',
      };
    } catch (e) {
      if (kDebugMode)
        debugPrint('Online barcode lookup error: ' + e.toString());
      return null;
    }
  }

  void _applyProductToBill(Map<String, dynamic> product) {
    if (entries.isEmpty) addEntry();
    Map<String, TextEditingController>? target;

    final String scanCode = (product['barcode'] ?? '').toString().trim();
    final String normalizedScanCode = _normalizeBarcode(scanCode);
    int targetIndex = -1;

    // 1ï¸âƒ£ SMART MATCHING: Priority Barcode (Structured or Legacy)
    if (scanCode.isNotEmpty) {
      for (int i = 0; i < entries.length; i++) {
        final e = entries[i];
        String storedBarcode = (e['barcode']?.text ?? '').trim();

        // 🧪 Deep Match: Check if barcode is stored inside the item name (Legacy cleanup)
        if (storedBarcode.isEmpty) {
          String itemName = e['item']?.text?.trim() ?? '';
          if (itemName.endsWith('_$scanCode') ||
              _normalizeBarcode(itemName) == normalizedScanCode) {
            storedBarcode = scanCode;
          }
        }

        if (_normalizeBarcode(storedBarcode) == normalizedScanCode) {
          target = e;
          targetIndex = i;
          break;
        }
      }
    }

    // 2ï¸âƒ£ Match by name if no barcode match
    if (target == null) {
      String pName = (product['name']?.toString() ?? '').trim().toLowerCase();
      // Legacy cleanup for search query
      if (pName.contains('_') &&
          scanCode.isNotEmpty &&
          pName.endsWith(scanCode)) {
        pName = pName.substring(0, pName.lastIndexOf('_')).trim();
      }

      if (pName.isNotEmpty &&
          !['product', 'retail product', 'unknown'].contains(pName)) {
        for (int i = 0; i < entries.length; i++) {
          final e = entries[i];
          String entryName = e['item']?.text?.trim().toLowerCase() ?? '';
          // Legacy cleanup for existing entry name
          if (entryName.contains('_')) {
            final parts = entryName.split('_');
            if (parts.length > 1 && parts.last.length >= 8) {
              entryName = entryName
                  .substring(0, entryName.lastIndexOf('_'))
                  .trim();
            }
          }

          if (entryName == pName) {
            target = e;
            targetIndex = i;
            break;
          }
        }
      }
    }

    // 3ï¸âƒ£ Match empty slot
    if (target == null) {
      for (int i = 0; i < entries.length; i++) {
        final e = entries[i];
        if (e['item']?.text.trim().isEmpty ??
            true && (e['barcode']?.text.trim().isEmpty ?? true)) {
          target = e;
          targetIndex = i;
          break;
        }
      }
    }

    // 4ï¸âƒ£ Create new slot
    if (target == null) {
      addEntry();
      target = entries.last;
      targetIndex = entries.length - 1;
    }

    // â”€â”€ APPLY DATA â”€â”€
    setState(() {
      _lastAddedRowIndex = targetIndex;

      String cleanName = (product['name']?.toString() ?? '').trim();
      // Only strip if it ends with the barcode to avoid truncating names with underscores
      if (scanCode.isNotEmpty && cleanName.endsWith('_$scanCode')) {
        cleanName = cleanName.substring(
          0,
          cleanName.length - scanCode.length - 1,
        );
      } else if (cleanName.contains('_')) {
        // Fallback for when name has barcode but maybe slightly different format
        String lastPart = cleanName.split('_').last;
        if (lastPart == scanCode) {
          cleanName = cleanName.substring(0, cleanName.lastIndexOf('_'));
        }
      }

      if (target != null &&
          target['item'] != null &&
          target['item']!.text.isEmpty) {
        target['item']!.text = cleanName;
        if (target['qty'] != null) {
          target['qty']!.text = '1';
        }
      } else if (target != null && target['qty'] != null) {
        int currentQty = int.tryParse(target['qty']!.text) ?? 1;
        target['qty']!.text = (currentQty + 1).toString();
      }

      if (normalizedScanCode.isNotEmpty && target != null) {
        if (target['barcode'] == null) {
          target['barcode'] = TextEditingController(text: scanCode);
        } else {
          target['barcode']!.text = scanCode;
        }
      }

      if (target != null) {
        final source = (product['source'] ?? '').toString();
        final isCatalogRecord =
            source != 'Sales History' &&
            source != 'Verified Online Catalog' &&
            source != 'Manual Entry';
        final rawProductId = isCatalogRecord
            ? (product['id'] ?? product['product_id'] ?? '').toString().trim()
            : '';
        if (target['product_id'] == null) {
          target['product_id'] = TextEditingController(text: rawProductId);
        } else {
          target['product_id']!.text = rawProductId;
        }
        final catPriceVal =
            double.tryParse(product['price']?.toString() ?? '0') ?? 0;
        final catPriceStr = isCatalogRecord && catPriceVal > 0
            ? catPriceVal.toString()
            : '';
        if (target['catalog_price'] == null) {
          target['catalog_price'] = TextEditingController(text: catPriceStr);
        } else {
          target['catalog_price']!.text = catPriceStr;
        }
      }

      double priceValue =
          double.tryParse(product['price']?.toString() ?? '0') ?? 0;
      if (priceValue > 0 && target != null && target['price'] != null) {
        target['price']!.text = priceValue.toString();
      } else if (target != null && target['price'] != null) {
        // If price is 0 (new product/new user), we clear it or set to empty
        // so the 'Enter Price' validation is triggered and user is forced to enter it.
        target['price']!.text = '';
      }

      String gstValue = (product['gst'] ?? _getDefaultGst(cleanName))
          .toString();
      if (target != null && target['gst'] == null) {
        target['gst'] = TextEditingController(text: gstValue);
      } else if (target != null && target['gst'] != null) {
        target['gst']!.text = gstValue;
      }

      calculateTotal();
      HapticFeedback.mediumImpact();
    });

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _lastAddedRowIndex = null);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); // Remove lifecycle observer
    // FIX-2: Dispose _speechToText resources before cleanup
    _speechToText.stop();
    _speechToText.cancel();

    PaymentDetectionService.isActiveSalesBill = false;
    PaymentDetectionService().clearBill();
    unawaited(syncExpectedPaymentBill(null));
    _paymentSubscription?.cancel();
    _totalPulseController.dispose();
    _entranceController.dispose();
    // Dispose voice pulse controllers
    for (var controller in _voicePulseControllers) {
      controller.dispose();
    }
    customerPhoneController.dispose();

    // Safe disposal with null checks
    for (var entry in entries) {
      entry['item']?.dispose();
      entry['qty']?.dispose();
      entry['price']?.dispose();
      entry['gst']?.dispose();
      entry['barcode']?.dispose();
      entry['discount']
          ?.dispose(); // Added missing discount controller disposal
    }

    _dueDateController.dispose();
    super.dispose();
  }

  // 🔧 FIX: Handle app lifecycle changes - OFFLINE-FIRST MODE
  // No longer forces logout on app resume - session persists indefinitely
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (kDebugMode)
        debugPrint('🔄 App resumed - session persists (offline-first mode)');
      // No session refresh needed - user stays logged in
      _recheckSmsPermission();
    }
  }

  // 🔧 FIX: Session check - OFFLINE-FIRST MODE
  // No longer shows session expired warnings - session persists indefinitely
  Future<void> _refreshSessionIfNeeded() async {
    try {
      final tokenValid = await SessionManagementService.isTokenValid();
      if (tokenValid) {
        if (kDebugMode) debugPrint('✅ Session valid - user stays logged in');
      } else {
        if (kDebugMode) debugPrint('⚠️ No valid session - user needs to login');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Session check error: $e');
    }
  }

  // 🔒 DATA VALIDATION: Validate sale data before saving
  bool _validateSaleData() {
    if (entries.isEmpty) {
      if (mounted) setState(() => message = 'Please add at least one item');
      return false;
    }

    // Validate each entry
    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final itemName = entry['item']?.text.trim();
      final qtyText = entry['qty']?.text.trim();
      final priceText = entry['price']?.text.trim();

      // Check required fields
      if (itemName == null || itemName.isEmpty) {
        if (mounted) setState(() => message = 'Item ${i + 1} is missing name');
        return false;
      }

      if (qtyText == null || qtyText.isEmpty) {
        if (mounted)
          setState(() => message = 'Item ${i + 1} is missing quantity');
        return false;
      }

      if (priceText == null || priceText.isEmpty) {
        if (mounted) setState(() => message = 'Item ${i + 1} is missing price');
        return false;
      }

      // Validate numeric values
      // Weight/volume products can be billed fractionally (for example 0.5 kg).
      final quantity = double.tryParse(qtyText);
      if (quantity == null || !quantity.isFinite || quantity <= 0) {
        if (mounted)
          setState(
            () => message = 'Item ${i + 1} has invalid quantity: $qtyText',
          );
        return false;
      }

      final price = double.tryParse(priceText);
      if (price == null || !price.isFinite || price < 0) {
        if (mounted)
          setState(
            () => message = 'Item ${i + 1} has invalid price: $priceText',
          );
        return false;
      }

      // Validate GST if enabled
      if (_withTax) {
        final gstText = entry['gst']?.text?.trim();
        if (gstText != null && gstText.isNotEmpty) {
          final gst = double.tryParse(gstText);
          if (gst == null || gst < 0 || gst > 30) {
            if (mounted)
              setState(
                () => message = 'Item ${i + 1} has invalid GST rate: $gstText',
              );
            return false;
          }
        }
      }
    }

    // Validate customer if provided
    final customerPhone = customerPhoneController.text.trim();
    if (customerPhone.isNotEmpty) {
      if (!RegExp(r'^[0-9]{10}$').hasMatch(customerPhone)) {
        if (mounted)
          setState(
            () => message = 'Invalid phone number format (10 digits required)',
          );
        return false;
      }
    }

    return true;
  }

  // 🔒 STOCK VALIDATION: Check stock availability before sale
  Future<bool> _validateStockAvailability() async {
    // The active product list is already loaded for search/voice billing.
    // Check known stock from that snapshot instead of doing one HTTP request
    // per invoice line. Unlisted custom lines are sellable and have no stock
    // identity, so they must never block checkout.
    String normalize(String value) => value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    for (final entry in entries) {
      final itemName = entry['item']?.text.trim() ?? '';
      final quantity = double.tryParse(entry['qty']?.text.trim() ?? '') ?? 0;
      if (itemName.isEmpty || !quantity.isFinite || quantity <= 0) continue;

      final barcode = entry['barcode']?.text.trim() ?? '';
      Map<String, dynamic>? matched;
      for (final product in _knownProducts) {
        if (product['source'] == 'Sales History') continue;
        final productName =
            (product['product_name'] ??
                    product['name'] ??
                    product['productName'] ??
                    '')
                .toString();
        final productCodes = <String>{
          (product['barcode'] ??
                  product['bar_code'] ??
                  product['sku'] ??
                  product['product_code'] ??
                  '')
              .toString()
              .trim(),
          (product['id'] ?? product['product_id'] ?? product['productId'] ?? '')
              .toString()
              .trim(),
        }..removeWhere((code) => code.isEmpty);
        if (normalize(productName) == normalize(itemName) ||
            (barcode.isNotEmpty && productCodes.contains(barcode))) {
          matched = product;
          break;
        }
      }

      // No current inventory match means a custom bill line; leave it alone.
      if (matched == null) continue;

      final stockRaw =
          matched['current_stock'] ??
          matched['stock'] ??
          matched['stock_quantity'] ??
          matched['available_stock'] ??
          matched['quantity'];
      final stock = stockRaw is num
          ? stockRaw.toDouble()
          : double.tryParse(stockRaw?.toString() ?? '');
      // Missing/stale cache stock is not treated as zero. The invoice sync
      // path remains responsible for authoritative server-side reconciliation.
      if (stock == null || !stock.isFinite) continue;

      if (quantity > stock) {
        if (mounted) {
          setState(() {
            message =
                'Insufficient stock for ' +
                itemName +
                '. Available: ' +
                stock.toStringAsFixed(stock % 1 == 0 ? 0 : 3) +
                ', requested: ' +
                quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 3) +
                '.';
          });
        }
        return false;
      }
    }

    return true;
  }

  // â”€â”€ HYBRID: Partial Cash Dialog â”€â”€
  void _showPartialCashDialog() {
    final TextEditingController amountController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: LiveTranslatedText(
          'Record Cash Payment (₹)',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.black87,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LiveTranslatedText(
              'Remaining Due: ₹${(totalAmount - _paidAmount).toStringAsFixed(2)}',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.redAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              decoration: InputDecoration(
                hint: LiveTranslatedText('Enter cash amount'),
                prefixText: '₹ ',
                prefixStyle: GoogleFonts.poppins(
                  color: Colors.black54,
                  fontWeight: FontWeight.bold,
                ),
                filled: true,
                isDense: true,
                fillColor: Colors.grey.shade100,
                suffixIcon: GuidedFieldControls(
                  step: 'inputField',
                  controller: amountController,
                  languageCode: context
                      .read<LanguageProvider>()
                      .locale
                      .languageCode,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  borderSide: const BorderSide(
                    color: Color(0xFF10B981),
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: LiveTranslatedText(
              'CANCEL',
              style: GoogleFonts.poppins(
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(amountController.text) ?? 0.0;
              if (val > 0) {
                final double currentTotal = totalAmount;
                final double acceptedAmount = math
                    .min(val, math.max(0.0, currentTotal - _paidAmount))
                    .toDouble();
                if (acceptedAmount <= 0) return;
                setState(() {
                  _paidAmount += acceptedAmount;
                  if (SalePaymentPolicy.isFullyPaid(
                    _paidAmount,
                    currentTotal,
                  )) {
                    _paidAmount = currentTotal;
                    _paymentConfirmed = true;
                  }
                });
                Navigator.pop(ctx);
                PaymentDetectionService().recordBillPayment(acceptedAmount);
                unawaited(syncRecordedBillPayment(acceptedAmount));

                // Voice Announcement for the received cash portion
                final double remaining = SalePaymentPolicy.remainingDue(
                  _paidAmount,
                  currentTotal,
                );
                if (remaining > 0) {
                  PaymentAnnouncementService().announceReceipt(
                    amount: acceptedAmount,
                    language: _paymentSoundLang,
                    mode: _announcementMode,
                    isPartial: true,
                    remaining: remaining,
                  );
                } else {
                  PaymentAnnouncementService().announceReceipt(
                    amount: acceptedAmount,
                    language: _paymentSoundLang,
                    mode: _announcementMode,
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            child: LiveTranslatedText(
              'ADD CASH',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // â”€â”€ Lifecycle â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // Add lifecycle observer
    PrinterService.autoConnect();
    GuidedVoiceService.instance.registerScreenGuide('sale');
    addEntry();
    _productCatalogLoadFuture = _loadLocalProducts();
    _loadLocalCustomers();
    unawaited(_primeBillNumberSequence());
    unawaited(_refreshActiveFlashSaleFromBackend());

    // 🔧 FIX: Refresh session when app starts to ensure authentication is valid
    _refreshSessionIfNeeded();

    // 🔄 Auto-sync queued actions when app starts — handled app-wide by
    // main.dart's _processSyncQueue; a second processor here could POST the
    // same legacy queued sale twice.

    // Optimized: Unused animations removed for better performance on small phones
    _totalPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    if (!LowMemoryPerformance.useReducedMotion) {
      _totalPulseController.repeat(reverse: true);
    } else {
      _totalPulseController.value = 1.0;
    }
    _totalPulse = Tween<double>(begin: .6, end: 1.0).animate(
      CurvedAnimation(parent: _totalPulseController, curve: Curves.easeInOut),
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _entranceFade = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _entranceSlide =
        Tween<Offset>(begin: const Offset(0, .06), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: Curves.easeOutCubic,
          ),
        );
    _entranceController.forward();

    // The first time each signed-in account opens Add Sale, speak the steps
    // in that account's chosen language. The AppBar speaker repeats the guide.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_speakSaleGuideOncePerAccount());
      unawaited(_loadPosContrastPref());
      unawaited(_checkAndOfferDraftRecovery());
      if (widget.openVoiceOnStart) {
        _openVoiceBillingAssistant();
      } else {
        unawaited(_maybeStartFirstSaleCoach());
      }
    });

    // Initialize voice pulse controllers
    _voicePulseControllers = List.generate(
      3,
      (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
      ),
    );

    // Start them with staggered delays only when reduced motion is off
    if (!LowMemoryPerformance.useReducedMotion) {
      for (int i = 0; i < _voicePulseControllers.length; i++) {
        Future.delayed(Duration(milliseconds: i * 500), () {
          if (mounted) {
            _voicePulseControllers[i].repeat();
          }
        });
      }
    }
    _loadPaymentConfig();
    _checkPaymentPermissions();
  }

  Future<void> _maybeStartFirstSaleCoach() async {
    final show = await TutorialService.shouldShowFirstSaleCoach();
    if (!mounted || !show) return;
    setState(() => _showFirstSaleCoach = true);
  }

  Future<void> _loadPosContrastPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _posHighContrast = prefs.getBool('pos_high_contrast') ?? false,
    );
  }

  Future<void> _togglePosContrast() async {
    final next = !_posHighContrast;
    setState(() => _posHighContrast = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pos_high_contrast', next);
  }

  Future<void> _checkPaymentPermissions() async {
    if (kIsWeb) return;
    // Avoid double prompting if already shown in Dashboard
    await Future.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;

    final hasNotif = await PaymentDetectionService.hasNotificationPermission();
    final hasSms = (await Permission.sms.status).isGranted;
    if (mounted) {
      setState(() {
        _hasNotifPermission = hasNotif;
        _hasSmsPermission = hasSms;
      });
    }
    if ((!hasNotif || !hasSms) && mounted) {
      _showPermissionDialog(
        title: 'Enable Payment Detection',
        desc:
            'Allow notification access and SMS permission so Retail Mind can detect eligible incoming UPI and bank payment confirmations. You can continue recording sales manually without these permissions.',
        onConfirm: () => _requestSmsAccessAndRecheck(),
      );
    }
  }

  Future<void> _requestSmsAccessAndRecheck() async {
    if (!kIsWeb && !_hasNotifPermission && mounted) {
      await requestNotificationAccessWithDisclosure(context);
    }
    if (!kIsWeb && !_hasSmsPermission && mounted) {
      await requestSmsAccessWithDisclosure(context);
    }
    await _recheckSmsPermission();
  }

  Future<void> _recheckSmsPermission() async {
    try {
      final hasNotif =
          !kIsWeb && await PaymentDetectionService.hasNotificationPermission();
      final hasSms = !kIsWeb && (await Permission.sms.status).isGranted;
      final notifNewlyGranted = hasNotif && !_hasNotifPermission;
      final smsNewlyGranted = hasSms && !_hasSmsPermission;
      if (mounted) {
        setState(() {
          _hasNotifPermission = hasNotif;
          _hasSmsPermission = hasSms;
        });
      }
      if (notifNewlyGranted || smsNewlyGranted) {
        await restartBackgroundPaymentDetection();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Payment permission recheck failed: $e');
      }
    }
  }

  void _showPermissionDialog({
    required String title,
    required String desc,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Row(
          children: [
            const Icon(Icons.notifications_active, color: Color(0xFF10B981)),
            const SizedBox(width: 12),
            LiveTranslatedText(
              title,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: LiveTranslatedText(
          desc,
          style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: LiveTranslatedText(
              'LATER',
              style: GoogleFonts.poppins(color: Colors.white38),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              onConfirm();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: LiveTranslatedText(
              'ENABLE',
              style: GoogleFonts.poppins(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadPaymentConfig() async {
    final prefs = await SharedPreferences.getInstance();

    // Shop Details writes the UPI ID into scoped and encrypted storage.
    // Resolve the same sources here so the first bill works immediately after
    // setup, without requiring a restart or an unrelated page visit.
    var upiId =
        (await ScopedSharedPreferences.getString('primary_upi_id') ?? '')
            .trim();
    if (upiId.isEmpty) {
      upiId = (await ScopedSharedPreferences.getString('upi_id') ?? '').trim();
    }
    if (upiId.isEmpty) {
      upiId = (await SecurePreferencesService.getUpiId() ?? '').trim();
    }
    if (upiId.isEmpty) {
      // One-time migration for older installs that used unscoped preferences.
      upiId = (prefs.getString('upi_id') ?? '').trim();
    }
    if (upiId.isNotEmpty) {
      await ScopedSharedPreferences.setString('primary_upi_id', upiId);
      await ScopedSharedPreferences.setString('upi_id', upiId);
      await SecurePreferencesService.setUpiId(upiId);
    }

    final scopedShopName =
        (await ScopedSharedPreferences.getString('shop_name') ?? '').trim();
    final legacyShopName = (prefs.getString('shop_name') ?? '').trim();
    final resolvedShopName = scopedShopName.isNotEmpty
        ? scopedShopName
        : legacyShopName.isNotEmpty
        ? legacyShopName
        : 'Retail Shop';
    if (!mounted) return;

    final modeIndex = prefs.getInt('announcement_mode') ?? 1;
    final modes = AnnouncementMode.values;
    final safeModeIndex = modeIndex >= 0 && modeIndex < modes.length
        ? modeIndex
        : (modes.length > 1 ? 1 : 0);

    setState(() {
      _upiId = upiId.isNotEmpty ? upiId : null;
      _shopNameForDynamicQr = resolvedShopName;
      _paymentSoundEnabled = prefs.getBool('payment_sound_enabled') ?? true;
      _paymentSoundLang = prefs.getString('payment_sound_lang') ?? 'en-US';
      _speechInputLang =
          prefs.getString('speech_input_lang') ?? _paymentSoundLang;
      _announcementMode = modes[safeModeIndex];
    });
    PaymentDetectionService.isActiveSalesBill =
        !kIsWeb && totalAmount > 0 && _paymentSoundEnabled;

    _paymentSubscription?.cancel();
    _paymentSubscription = null;
    _billSessionId = DateTime.now().microsecondsSinceEpoch.toString();

    // Start automatic payment detection (Singleton Stream)
    if (_paymentSoundEnabled && !kIsWeb) {
      // Stale LIKELY re-announcements from a previously completed bill are
      // discarded by the listener's captured session ID.
      final String capturedSessionId = _billSessionId;

      _paymentSubscription = PaymentDetectionService().onPaymentDetected.listen((
        event,
      ) {
        if (!mounted || isLoading) return;

        // FIX-UPI-LOOP: Discard events that belong to a stale bill session.
        // This prevents LIKELY re-announce timers (from _scheduleLikelyReannounce)
        // from triggering the UPI prompt on a brand-new blank bill.
        if (capturedSessionId != _billSessionId) {
          if (kDebugMode)
            debugPrint(
              '⚠️ Stale session event discarded (session changed): ${event.fingerprint}',
            );
          return;
        }

        // 🔴 Force fresh total calculation synchronously
        final Map<String, double> totals = calculateTotal();
        final double freshTotal = totals['total'] ?? 0.0;

        // FIX-UPI-LOOP: Only process payment if the current bill has items entered.
        // This prevents the UPI prompt loop when the shopkeeper opens a blank new
        // bill and a stale UPI notification re-fires from the detection engine.
        if (freshTotal <= 0) {
          if (kDebugMode)
            debugPrint(
              '⚠️ Payment event ignored — no active bill (total=0): ${event.fingerprint}',
            );
          return;
        }

        // Pending and failed detections must not affect the received amount.
        if (event.isFailed || event.decision == PaymentDecision.rejected) {
          if (kDebugMode) {
            debugPrint(
              '⚠️ Failed or rejected payment ignored for accounting: ${event.fingerprint}',
            );
          }
          return;
        }
        final eventDirection = switch (event.direction) {
          PaymentTransactionDirection.incomingCredit =>
            PaymentDirection.credited,
          PaymentTransactionDirection.outgoingDebit => PaymentDirection.debited,
          PaymentTransactionDirection.unknown => VoiceBuilder.detectDirection(
            event.rawText,
          ),
        };
        if (event.hasReferenceConflict) {
          final conflictedReference = event.normalizedReferenceId;
          final previous = conflictedReference == null
              ? null
              : _processedReferenceEvents[conflictedReference];
          _showPaymentReferenceConflict(event, previous);
          return;
        }

        if (event.isDuplicate ||
            !event.amount.isFinite ||
            event.amount <= 0 ||
            eventDirection != PaymentDirection.credited) {
          if (kDebugMode) {
            debugPrint(
              '⚠️ Payment requires verification or is not an incoming credit; '
              'no paid amount updated.',
            );
          }
          return;
        }
        // Check known references before asking for merchant confirmation.
        // A second alert that reuses a reference with a different amount or
        // direction is a conflict, not a fresh receipt.
        final normalizedReference = event.normalizedReferenceId;
        if (normalizedReference != null) {
          final previousReferenceEvent =
              _processedReferenceEvents[normalizedReference] ??
              _findRecentPaymentCandidateByReference(normalizedReference);
          if (previousReferenceEvent != null &&
              previousReferenceEvent.id != event.id) {
            if (event.hasReferenceConflictWith(previousReferenceEvent)) {
              _showPaymentReferenceConflict(event, previousReferenceEvent);
            } else if (kDebugMode) {
              debugPrint(
                '⚠️ Duplicate payment reference ignored: $normalizedReference',
              );
            }
            return;
          }
        }

        if (!event.isMerchantConfirmed) {
          final echo = _classifyRecentPaymentCandidate(event);
          if (echo.verdict == SaleEchoVerdict.hardEcho) {
            if (kDebugMode) {
              debugPrint(
                '⚠️ Repeated payment alert ignored (${echo.reason}): '
                '${event.amount} from ${event.app.name}',
              );
            }
            return;
          }
          if (echo.verdict == SaleEchoVerdict.possibleRepeat) {
            final covered = SalePaymentEchoPolicy.billAlreadyCovered(
              remainingDue: math.max(0.0, freshTotal - _paidAmount).toDouble(),
              pendingAmounts: [
                ..._pendingPaymentConfirmations.map(
                  (pending) => pending.amount,
                ),
                if (_confirmationInDialog != null)
                  _confirmationInDialog!.amount,
              ],
              amount: event.amount,
            );
            if (covered) {
              if (kDebugMode) {
                debugPrint(
                  '⚠️ Repeat of alerts already covering this bill '
                  '(${echo.reason}): ${event.amount} from ${event.app.name}',
                );
              }
              return;
            }
            _possibleRepeatConfirmationIds.add(event.id);
          }
          if (event.decision == PaymentDecision.likely) {
            _queueSalePaymentConfirmation(event, capturedSessionId);
          }
          return;
        }

        final remainingDue = math.max(0.0, freshTotal - _paidAmount).toDouble();
        final acceptedAmount = SalePaymentPolicy.resolveDetectedReceiptAmount(
          detectedAmount: event.amount,
          remainingDue: remainingDue,
          isIncomingCredit: eventDirection == PaymentDirection.credited,
          isMerchantConfirmed: event.isMerchantConfirmed,
          isFailed: event.isFailed,
          isDuplicate: event.isDuplicate,
          hasReferenceConflict: event.hasReferenceConflict,
        );
        if (acceptedAmount == null || acceptedAmount <= 0) return;

        if (_processedPaymentIds.contains(event.fingerprint) ||
            _isDuplicateCrossSourcePayment(event)) {
          if (kDebugMode)
            debugPrint(
              '⚠️ Payment event already applied or matched another alert: '
              '${event.fingerprint}',
            );
          return;
        }
        _processedPaymentIds.add(event.fingerprint);
        _rememberRecentPaymentCandidate(event);
        // FIX-1: Cap at 100 entries, FIFO rollover.
        if (_processedPaymentIds.length > 100) {
          _processedPaymentIds.remove(_processedPaymentIds.first);
        }
        if (normalizedReference != null) {
          _processedReferenceEvents[normalizedReference] = event;
          if (_processedReferenceEvents.length > 100) {
            _processedReferenceEvents.remove(
              _processedReferenceEvents.keys.first,
            );
          }
        }
        _recentAppliedPaymentEvents.add(event);
        if (_recentAppliedPaymentEvents.length > 20) {
          _recentAppliedPaymentEvents.removeAt(0);
        }

        // 🟢 Handle Success/Failure Logic
        final updatedPaidAmount = math
            .min(freshTotal, _paidAmount + acceptedAmount)
            .toDouble();
        final fullyPaid = freshTotal - updatedPaidAmount <= 0.01;
        setState(() {
          // FIX-UPI-LOOP: Only switch to Online/UPI mode if bill has items (freshTotal > 0).
          // Previously this unconditionally set _isOnlinePayment = true causing blank
          // bills to switch mode and show the payment waiting UI repeatedly.
          if (freshTotal > 0) {
            _isOnlinePayment = true;
          }
          _pendingDetectedPaymentAmount = null;

          // Add to History (keep last 5)
          _recentHistory.insert(0, event);
          if (_recentHistory.length > 5) _recentHistory.removeLast();

          _paidAmount = updatedPaidAmount;
          _paymentConfirmed = fullyPaid;
        });
        // Confirmation handling already applies this event to the local
        // BillContext. Reuse its stable identity so this listener cannot count
        // that same receipt a second time, while the background isolate still
        // receives one sync command for its separate context.
        PaymentDetectionService().recordBillPayment(
          acceptedAmount,
          idempotencyKey: event.fingerprint,
        );
        unawaited(
          syncRecordedBillPayment(
            acceptedAmount,
            idempotencyKey: event.fingerprint,
          ),
        );

        // UI Feedback only — Announcement is handled by the Detection Engine
        if (!mounted) return;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              event.isFailed
                  ? 'Payment failed.'
                  : (_paymentConfirmed
                        ? 'Payment received ₹${acceptedAmount.toStringAsFixed(2)}. Bill fully paid. Save Sales is now enabled.'
                        : 'Payment received ₹${acceptedAmount.toStringAsFixed(2)}. Total received ₹${_paidAmount.toStringAsFixed(2)}. ₹${(freshTotal - _paidAmount).toStringAsFixed(2)} left to pay.'),
            ),
            backgroundColor: event.isFailed
                ? Colors.red
                : (_paymentConfirmed
                      ? const Color(0xFF10B981)
                      : Colors.orange.shade800),
          ),
        );
        // Do not submit the sale implicitly. The state above marks the bill
        // paid and enables Save Sales; the merchant remains in control of
        // committing the invoice after reviewing the final bill.
      });
    }
  }

  void _queueSalePaymentConfirmation(PaymentEvent event, String billSessionId) {
    if (!_queuedPaymentConfirmationIds.add(event.id)) return;
    if (_queuedPaymentConfirmationIds.length > 500) {
      _queuedPaymentConfirmationIds.remove(_queuedPaymentConfirmationIds.first);
    }
    _pendingPaymentConfirmations.add(event);
    if (!_paymentConfirmationDialogShowing) {
      unawaited(_showNextSalePaymentConfirmation(billSessionId));
    }
  }

  Future<void> _showNextSalePaymentConfirmation(String billSessionId) async {
    if (billSessionId != _billSessionId) {
      _pendingPaymentConfirmations.clear();
      return;
    }
    if (!mounted ||
        _paymentConfirmationDialogShowing ||
        _pendingPaymentConfirmations.isEmpty) {
      return;
    }

    _paymentConfirmationDialogShowing = true;
    final event = _pendingPaymentConfirmations.removeAt(0);
    _confirmationInDialog = event;
    try {
      final currentTotal = calculateTotal()['total'] ?? 0.0;
      final remainingDue = math.max(0.0, currentTotal - _paidAmount).toDouble();
      final estimatedReceipt = math.min(event.amount, remainingDue).toDouble();
      final possibleRepeat = _possibleRepeatConfirmationIds.remove(event.id);
      if (SalePaymentPolicy.isFullyPaid(_paidAmount, currentTotal)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: LiveTranslatedText(
                'Payment ₹${event.amount.toStringAsFixed(2)} detected, but this bill is already fully paid. It was not added to this sale.',
              ),
            ),
          );
        }
        return;
      }
      final locale = Localizations.localeOf(context);
      final shouldConfirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            AppLocalization.translateText(
              'Payment detected',
              languageCode: locale.languageCode,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalization.translateText(
                  '₹${event.amount.toStringAsFixed(2)} via ${event.appDisplayName}',
                  languageCode: locale.languageCode,
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (event.payerName?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Text(
                  AppLocalization.translateText(
                    'Payer: ${event.payerName}',
                    languageCode: locale.languageCode,
                  ),
                ),
              ],
              if (event.referenceId?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  AppLocalization.translateText(
                    'Reference: ${event.referenceId}',
                    languageCode: locale.languageCode,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                AppLocalization.translateText(
                  'Current balance ₹${remainingDue.toStringAsFixed(2)}. If verified, this sale will show ₹${(remainingDue - estimatedReceipt).toStringAsFixed(2)} remaining.',
                  languageCode: locale.languageCode,
                ),
              ),
              if (possibleRepeat) ...[
                const SizedBox(height: 10),
                Text(
                  AppLocalization.translateText(
                    'This may be the same payment as an earlier alert (same amount, different source). Confirm only if the customer really paid again.',
                    languageCode: locale.languageCode,
                  ),
                  style: TextStyle(
                    color: Colors.orange.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                AppLocalization.translateText(
                  'Check your bank or UPI account before confirming. Until confirmed, this amount is not added to the sale.',
                  languageCode: locale.languageCode,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                AppLocalization.translateText(
                  'Not received',
                  languageCode: locale.languageCode,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                AppLocalization.translateText(
                  'I verified it',
                  languageCode: locale.languageCode,
                ),
              ),
            ),
          ],
        ),
      );

      if (!mounted || billSessionId != _billSessionId) return;
      if (shouldConfirm == true) {
        final confirmed = await PaymentDetectionService()
            .confirmDetectedPayment(event);
        if (!confirmed && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: LiveTranslatedText(
                'Could not confirm this payment. No amount was added to the sale.',
              ),
            ),
          );
        }
      } else {
        PaymentDetectionService().rejectDetectedPayment(event);
        unawaited(syncRejectedBillPayment(event.id));
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          'Sales payment confirmation prompt failed: $error\n$stackTrace',
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LiveTranslatedText(
              'Could not show payment confirmation. No amount was added to the sale.',
            ),
          ),
        );
      }
    } finally {
      _confirmationInDialog = null;
      _paymentConfirmationDialogShowing = false;
      if (mounted && _pendingPaymentConfirmations.isNotEmpty) {
        unawaited(_showNextSalePaymentConfirmation(billSessionId));
      }
    }
  }

  static bool _isBankRelayPaymentApp(PaymentApp app) => const {
    PaymentApp.bankSms,
    PaymentApp.bankApp,
    PaymentApp.icici,
    PaymentApp.sbiYono,
    PaymentApp.axis,
    PaymentApp.hdfc,
    PaymentApp.payzapp,
  }.contains(app);

  static bool _isUplikePaymentApp(PaymentApp app) => const {
    PaymentApp.googlePay,
    PaymentApp.phonePe,
    PaymentApp.paytm,
    PaymentApp.amazonPay,
    PaymentApp.bhim,
    PaymentApp.whatsappPay,
    PaymentApp.cred,
  }.contains(app);

  PaymentEvent? _findRecentPaymentCandidateByReference(String reference) {
    final now = DateTime.now();
    _recentPaymentCandidates.removeWhere(
      (candidate) =>
          now.difference(candidate.timestamp).abs() >
          const Duration(minutes: 12),
    );
    for (final candidate in _recentPaymentCandidates.reversed) {
      if (candidate.normalizedReferenceId == reference) return candidate;
    }
    return null;
  }

  void _rememberRecentPaymentCandidate(PaymentEvent event) {
    _recentPaymentCandidates.removeWhere(
      (candidate) => candidate.id == event.id,
    );
    _recentPaymentCandidates.add(event);
    if (_recentPaymentCandidates.length > 100) {
      _recentPaymentCandidates.removeAt(0);
    }
    final cutoff = DateTime.now().subtract(const Duration(minutes: 12));
    _recentPaymentCandidates.removeWhere(
      (candidate) => candidate.timestamp.isBefore(cutoff),
    );
  }

  String _echoDirectionKey(PaymentEvent event) {
    final direction = event.direction == PaymentTransactionDirection.unknown
        ? VoiceBuilder.detectDirection(event.rawText)
        : event.direction == PaymentTransactionDirection.incomingCredit
        ? PaymentDirection.credited
        : PaymentDirection.debited;
    return switch (direction) {
      PaymentDirection.credited => 'credit',
      PaymentDirection.debited => 'debit',
      PaymentDirection.unknown => 'unknown',
    };
  }

  SaleEchoCandidate _echoCandidateOf(PaymentEvent event) => SaleEchoCandidate(
    id: event.id,
    amount: event.amount,
    direction: _echoDirectionKey(event),
    appKey: event.app.name,
    appFamily: _isBankRelayPaymentApp(event.app)
        ? 'bankRelay'
        : _isUplikePaymentApp(event.app)
        ? 'uplike'
        : 'other',
    at: event.timestamp,
    reference: event.normalizedReferenceId,
    sourceFingerprint: event.sourceEventFingerprint,
    text: event.rawText.toLowerCase().trim(),
  );

  SaleEchoResult _classifyRecentPaymentCandidate(PaymentEvent event) {
    final now = event.timestamp;
    _recentPaymentCandidates.removeWhere(
      (candidate) =>
          now.difference(candidate.timestamp).abs() >
          const Duration(minutes: 12),
    );
    final result = SalePaymentEchoPolicy.classify(
      _echoCandidateOf(event),
      _recentPaymentCandidates.map(_echoCandidateOf),
    );
    _rememberRecentPaymentCandidate(event);
    return result;
  }

  void _showPaymentReferenceConflict(
    PaymentEvent event, [
    PaymentEvent? previous,
  ]) {
    final amountConflict =
        previous != null && (event.amount - previous.amount).abs() >= 0.01;
    final detail = previous == null
        ? 'This reference is already marked as conflicting in local payment history.'
        : amountConflict
        ? 'The same reference was previously recorded for ₹${previous.amount.toStringAsFixed(2)}, but this alert reports ₹${event.amount.toStringAsFixed(2)}.'
        : 'The same reference appears with conflicting transaction direction.';
    final reviewEvent = event.copyWith(
      decision: PaymentDecision.likely,
      verificationStatus: PaymentVerificationStatus.unverified,
      isDuplicate: true,
      hasReferenceConflict: true,
    );
    if (!mounted) return;
    setState(() {
      _recentHistory.insert(0, reviewEvent);
      if (_recentHistory.length > 5) _recentHistory.removeLast();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        backgroundColor: Colors.red.shade700,
        content: LiveTranslatedText(
          'Payment reference conflict. $detail No additional amount was recorded. Check the bank statement before resolving this receipt.',
        ),
      ),
    );
  }

  bool _isDuplicateCrossSourcePayment(PaymentEvent event) {
    final reference = event.normalizedReferenceId;
    if (reference == null) {
      // Amount/time similarity is not transaction identity. Without a UTR,
      // keep the event on the merchant-confirmation path instead of silently
      // discarding a potentially legitimate repeated payment.
      return false;
    }
    return _recentAppliedPaymentEvents.any(
      (previous) => previous.normalizedReferenceId == reference,
    );
  }

  void _showFullScreenQr(Uint8List bytes) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  LiveTranslatedText(
                    'Customer Scan QR',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.black54,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Container(
              padding: const EdgeInsets.all(30),
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.grey.withValues(alpha: 0.2),
                      ),
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                    padding: AppSpacing.paddingSm,
                    child: LowMemoryPerformance.memoryImage(
                      bytes,
                      logicalSize: 280,
                      devicePixelRatio:
                          MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2,
                      width: 280,
                      height: 280,
                      fit: BoxFit.contain,
                      maxPixels: 720,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  LiveTranslatedText(
                    '₹${totalAmount.toStringAsFixed(2)}',
                    style: GoogleFonts.spaceMono(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  LiveTranslatedText(
                    'PAYMENT AMOUNT',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      letterSpacing: 2,
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: AppSpacing.paddingSm,
              decoration: BoxDecoration(
                color: Color(0xFF22C55E).withValues(alpha: 0.05),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.verified_user,
                    color: Color(0xFF22C55E),
                    size: 18,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  LiveTranslatedText(
                    'Secure Automatic Payment Detection Active',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: const Color(0xFF166534),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // â”€â”€ Logic (unchanged) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void addEntry() {
    setState(() {
      entries.add({
        'item': TextEditingController(),
        'qty': TextEditingController(
          text: '1',
        ), // Default to 1 for shopkeeper speed
        'price': TextEditingController(),
        'gst': TextEditingController(text: '18'),
        'barcode': TextEditingController(),
        'discount': TextEditingController(text: '0'), // Added per-item discount
        'product_id': TextEditingController(),
        'catalog_price': TextEditingController(),
      });
      _hapticLight();
    });
  }

  void removeEntry(int index) {
    if (entries.length > 1) {
      // 🛑 CRITICAL: Dispose controllers to prevent memory leaks
      final entry = entries[index];
      entry['item']?.dispose();
      entry['qty']?.dispose();
      entry['price']?.dispose();
      entry['gst']?.dispose();
      entry['barcode']?.dispose();
      entry['discount']?.dispose();
      entry['product_id']?.dispose();
      entry['catalog_price']?.dispose();

      setState(() {
        entries.removeAt(index);
        calculateTotal();
        _hapticMedium();
      });
    }
  }

  // Looks up any active flash sale from SharedPreferences (async), applies it
  // to _flashSaleDiscount, and re-runs calculateTotal() so the displayed
  // total picks up the discount once it's known.
  Future<void> _refreshActiveFlashSaleFromBackend({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastFlashSaleSyncAt != null &&
        now.difference(_lastFlashSaleSyncAt!) < const Duration(seconds: 15)) {
      return;
    }

    _lastFlashSaleSyncAt = now;
    try {
      final response = await ApiClient.getJson('/api/flash-sale/active');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final data = Map<String, dynamic>.from(decoded);
          final expiry = DateTime.tryParse(data['end_time']?.toString() ?? '');
          if (expiry != null && DateTime.now().isBefore(expiry)) {
            _activeFlashSale = {
              ...data,
              'status': 'ACTIVE',
              'discount': data['discount_pct'] ?? data['discount'] ?? 0,
              'expiry': data['end_time'],
            };
            await ScopedSharedPreferences.setString(
              'active_flash_sale',
              jsonEncode(_activeFlashSale),
            );
            if (mounted) calculateTotal();
            return;
          }
        }
      }

      if (response.statusCode == 404) {
        _activeFlashSale = null;
        _flashSaleDiscount = 0;
        await ScopedSharedPreferences.remove('active_flash_sale');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Backend flash sale lookup failed: $e');
      }
      if (_activeFlashSale == null) {
        try {
          final cached = await ScopedSharedPreferences.getString(
            'active_flash_sale',
          );
          if (cached != null && cached.isNotEmpty) {
            final decoded = jsonDecode(cached);
            if (decoded is Map) {
              _activeFlashSale = Map<String, dynamic>.from(decoded);
            }
          }
        } catch (_) {}
      }
    }
  }

  Map<String, dynamic>? _findSaleProductForEntry(
    Map<String, TextEditingController> entry,
  ) {
    final name = entry['item']?.text.trim().toLowerCase() ?? '';
    final barcode = entry['barcode']?.text.trim().toLowerCase() ?? '';

    for (final product in _localProducts.values) {
      final productName = (product['product_name'] ?? product['name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final productBarcode =
          (product['barcode'] ??
                  product['sku'] ??
                  product['product_code'] ??
                  '')
              .toString()
              .trim()
              .toLowerCase();
      if ((barcode.isNotEmpty && productBarcode == barcode) ||
          (name.isNotEmpty && productName == name)) {
        return product;
      }
    }

    for (final product in _knownProducts) {
      final productName =
          product['name']?.toString().trim().toLowerCase() ?? '';
      final productBarcode =
          product['barcode']?.toString().trim().toLowerCase() ?? '';
      if ((barcode.isNotEmpty && productBarcode == barcode) ||
          (name.isNotEmpty && productName == name)) {
        return product;
      }
    }
    return null;
  }

  double _flashSaleDiscountForEntry(Map<String, TextEditingController> entry) {
    final sale = _activeFlashSale;
    if (sale == null) return 0;

    final expiry = DateTime.tryParse(sale['expiry']?.toString() ?? '');
    if (expiry == null || !DateTime.now().isBefore(expiry)) return 0;

    final pct =
        (double.tryParse(
                  (sale['discount_pct'] ?? sale['discount'] ?? 0).toString(),
                ) ??
                0)
            .clamp(0, 100);
    if (pct <= 0) return 0;

    final product = _findSaleProductForEntry(entry);
    if (product == null) return 0;

    final productId =
        product['id']?.toString() ?? product['product_id']?.toString() ?? '';
    final productSku = (product['sku'] ?? product['barcode'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final productCategory =
        (product['category'] ?? product['category_name'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final ids =
        (sale['product_ids'] as List?)?.map((e) => e.toString()).toSet() ??
        <String>{};
    final skus =
        (sale['skus'] as List?)
            ?.map((e) => e.toString().trim().toLowerCase())
            .toSet() ??
        <String>{};
    final category = sale['category']?.toString().trim().toLowerCase() ?? '';

    final applies = ids.isNotEmpty
        ? ids.contains(productId)
        : skus.isNotEmpty
        ? skus.contains(productSku)
        : category == 'all' ||
              category == 'all products' ||
              category == '*' ||
              (category.isNotEmpty && category == productCategory);
    if (!applies) return 0;

    final qty = double.tryParse(entry['qty']?.text.trim() ?? '1') ?? 1;
    final price = double.tryParse(entry['price']?.text.trim() ?? '0') ?? 0;
    return (qty * price * (pct / 100)).clamp(0, qty * price);
  }

  Future<void> _applyFlashSaleDiscount(double subTotal) async {
    if (_activeFlashSale == null) {
      try {
        final cached = await ScopedSharedPreferences.getString(
          'active_flash_sale',
        );
        if (cached != null && cached.isNotEmpty) {
          final decoded = jsonDecode(cached);
          if (decoded is Map) {
            _activeFlashSale = Map<String, dynamic>.from(decoded);
          }
        }
      } catch (_) {}
    }

    final lastSync = _lastFlashSaleSyncAt;
    if (lastSync == null ||
        DateTime.now().difference(lastSync) >= const Duration(seconds: 15)) {
      unawaited(_refreshActiveFlashSaleFromBackend());
    }

    double flashSaleDiscount = 0.0;
    if (_activeFlashSale != null) {
      final expiry = DateTime.tryParse(
        _activeFlashSale!['expiry']?.toString() ?? '',
      );
      final status = (_activeFlashSale!['status'] ?? 'ACTIVE')
          .toString()
          .toUpperCase();
      if (expiry != null &&
          DateTime.now().isBefore(expiry) &&
          status == 'ACTIVE') {
        for (final entry in entries) {
          flashSaleDiscount += _flashSaleDiscountForEntry(entry);
        }
      }
    }

    if (mounted && (flashSaleDiscount - _flashSaleDiscount).abs() > 0.01) {
      setState(() => _flashSaleDiscount = flashSaleDiscount);
      Future.microtask(() {
        if (mounted) calculateTotal();
      });
    }
  }

  double _money2(double value) => double.parse(value.toStringAsFixed(2));

  double _money3(double value) => double.parse(value.toStringAsFixed(3));

  /// Per-line amounts BEFORE the bill-level scheme discount.
  ///
  /// Shared by calculateTotal() and _getProcessedItems() so the displayed
  /// total, the local history record and the backend invoice payload all use
  /// identical paise rounding. Only named rows count — an unnamed row with a
  /// price must never inflate the bill.
  Map<String, double> _lineBaseAmounts(
    Map<String, TextEditingController> entry,
  ) {
    final qtyText = entry['qty']?.text.trim() ?? '1';
    final qty = qtyText.isEmpty ? 1.0 : (double.tryParse(qtyText) ?? 0.0);
    final price = double.tryParse(entry['price']?.text.trim() ?? '0') ?? 0.0;
    final disc = double.tryParse(entry['discount']?.text.trim() ?? '0') ?? 0.0;
    var gstPct = double.tryParse(entry['gst']?.text.trim() ?? '0') ?? 0.0;
    if (!gstPct.isFinite) gstPct = 0.0;
    // The backend rejects GST rates outside 0–100; clamp instead of letting a
    // bad entry wedge the sale in the sync queue.
    gstPct = gstPct.clamp(0.0, 100.0);

    final q = _money3(qty);
    final p = _money2(price);
    final gross = _money2(q * p);
    final manualTotal = _money2((q * disc).clamp(0.0, gross));
    var flash = _money2(_flashSaleDiscountForEntry(entry));
    if (!flash.isFinite || flash < 0) flash = 0.0;
    flash = math.min(flash, math.max(0.0, gross - manualTotal));
    final preSchemeDiscount = _money2(math.min(manualTotal + flash, gross));
    final base = _money2(math.max(0.0, gross - preSchemeDiscount));
    return {
      'qty': q,
      'price': p,
      'gross': gross,
      'manualDiscount': manualTotal,
      'flashDiscount': flash,
      'preSchemeDiscount': preSchemeDiscount,
      'base': base,
      'gstRate': gstPct,
    };
  }

  /// Allocates the bill-level scheme discount across lines in exact paise
  /// (largest remainder) and computes each line's tax with the same
  /// GstCalculator call the backend sync path uses, so frontend totals,
  /// local history and the synced invoice agree to the paisa.
  List<Map<String, double>> _finalizeBillLines(
    List<Map<String, double>> lines,
    double schemeDiscount, {
    required bool withTax,
  }) {
    final basePaise = lines.map((l) => (l['base']! * 100).round()).toList();
    final totalBasePaise = basePaise.fold<int>(0, (sum, v) => sum + v);
    var schemePaise = (schemeDiscount * 100).round();
    if (schemePaise < 0) schemePaise = 0;
    if (schemePaise > totalBasePaise) schemePaise = totalBasePaise;

    final rawShares = List<double>.filled(lines.length, 0.0);
    final floors = List<int>.filled(lines.length, 0);
    var assigned = 0;
    for (var i = 0; i < lines.length; i++) {
      final raw = totalBasePaise == 0
          ? 0.0
          : schemePaise * basePaise[i] / totalBasePaise;
      rawShares[i] = raw;
      floors[i] = raw.floor();
      assigned += floors[i];
    }
    final order = List<int>.generate(lines.length, (i) => i)
      ..sort(
        (a, b) =>
            (rawShares[b] - floors[b]).compareTo(rawShares[a] - floors[a]),
      );
    final shares = List<int>.from(floors);
    var remaining = schemePaise - assigned;
    var cursor = 0;
    var guard = 0;
    while (remaining > 0 && lines.isNotEmpty && guard < lines.length * 2) {
      shares[order[cursor % order.length]]++;
      cursor++;
      remaining--;
      guard++;
    }

    final finalized = <Map<String, double>>[];
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      final discount = _money2(
        math.min(l['preSchemeDiscount']! + shares[i] / 100.0, l['gross']!),
      );
      final taxable = _money2(math.max(0.0, l['gross']! - discount));
      final tax = withTax
          ? GstCalculator.calculateItemGST(
              price: taxable,
              quantity: 1,
              gstRate: l['gstRate']!,
            ).totalGST
          : 0.0;
      finalized.add({
        ...l,
        'schemeShare': shares[i] / 100.0,
        'discount': discount,
        'taxable': taxable,
        'tax': _money2(tax),
        'totalWithTax': _money2(taxable + tax),
      });
    }
    return finalized;
  }

  Map<String, double> calculateTotal() {
    // Only named rows contribute — identical to _getProcessedItems(), which
    // is what actually gets billed. Previously an unnamed row containing a
    // price silently inflated the total without appearing on the invoice.
    final namedEntries = entries
        .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
        .toList();
    final lines = namedEntries.map(_lineBaseAmounts).toList();

    double subTotal = 0.0;
    double flashTotal = 0.0;
    for (final l in lines) {
      subTotal += l['gross']! - l['manualDiscount']!;
      flashTotal += l['flashDiscount']!;
    }
    subTotal = _money2(subTotal);
    flashTotal = _money2(flashTotal);

    // Apply best scheme discount
    try {
      final schemeItems = List.generate(namedEntries.length, (i) {
        final l = lines[i];
        return <String, dynamic>{
          'quantity': l['qty'],
          'price': l['price'],
          'product_name': namedEntries[i]['item']?.text ?? '',
        };
      });

      final schemeResult = SchemeEngine.applyBestScheme(schemeItems, subTotal);
      final schemeDiscount = _money2(
        (schemeResult['discount_amount'] as num?)?.toDouble() ?? 0,
      );
      _schemeDiscount = schemeDiscount;
      _activeSchemeName = schemeResult['scheme_name']?.toString() ?? '';
      if (mounted) setState(() {});

      // Flash sale discount requires an async SharedPreferences lookup, so it
      // can't be resolved inside this synchronous method. Kick it off here;
      // once it resolves, it updates _flashSaleDiscount and triggers a
      // recalculation so the total reflects it.
      _applyFlashSaleDiscount(subTotal);
    } catch (e) {
      // Keep the deterministic normal total, but surface the failed scheme
      // evaluation in diagnostics instead of silently hiding it.
      if (kDebugMode)
        debugPrint('⚠️ Scheme calculation failed; using normal total: $e');
      _schemeDiscount = 0.0;
      _activeSchemeName = '';
    }

    final finalized = _finalizeBillLines(
      lines,
      _schemeDiscount,
      withTax: _withTax,
    );
    double gstTotal = 0.0;
    double grand = 0.0;
    for (final f in finalized) {
      gstTotal += f['tax']!;
      grand += f['totalWithTax']!;
    }
    gstTotal = _money2(gstTotal);
    grand = _money2(grand);

    // Paise-exact CGST/SGST split: the two halves must always add back to
    // the total GST (previously both were total/2, off by 1 paisa on odd
    // totals).
    final double cgst = _money2(gstTotal / 2);
    final double sgst = _money2(gstTotal - cgst);

    if (mounted) {
      setState(() {
        totalSubtotal = subTotal;
        totalCgst = cgst;
        totalSgst = sgst;
        totalAmount = grand;
      });
      PaymentDetectionService.isActiveSalesBill =
          !kIsWeb && grand > 0 && _paymentSoundEnabled;

      if (grand > 0) {
        PaymentDetectionService().setBillExpected(grand);
        unawaited(syncExpectedPaymentBill(grand));
        unawaited(_autoSaveBillDraft());
      } else {
        PaymentDetectionService().clearBill();
        unawaited(syncExpectedPaymentBill(null));
        unawaited(_clearBillDraft());
      }
    }

    return {
      'subtotal': subTotal,
      'cgst': cgst,
      'sgst': sgst,
      'tax': gstTotal,
      'total': grand,
      'flash_discount': flashTotal,
      'scheme_discount': _schemeDiscount,
    };
  }

  static const String _draftKey = 'retail_mind_active_bill_draft';

  Future<void> _autoSaveBillDraft() async {
    try {
      final validEntries = entries
          .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
          .map(
            (e) => {
              'item': e['item']?.text ?? '',
              'qty': e['qty']?.text ?? '',
              'price': e['price']?.text ?? '',
              'gst': e['gst']?.text ?? '18',
              'barcode': e['barcode']?.text ?? '',
            },
          )
          .toList();
      final prefs = await SharedPreferences.getInstance();
      if (validEntries.isEmpty) {
        await prefs.remove(_draftKey);
      } else {
        await prefs.setString(
          _draftKey,
          jsonEncode({
            'timestamp': DateTime.now().toIso8601String(),
            'entries': validEntries,
            'customer_name': customerNameController.text.trim(),
            'customer_phone': customerPhoneController.text.trim(),
          }),
        );
      }
    } catch (e) {
      debugPrint('[DraftSave] Failed to auto-save draft: $e');
    }
  }

  Future<void> _clearBillDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
    } catch (_) {}
  }

  Future<void> _checkAndOfferDraftRecovery() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty) return;

      final data = jsonDecode(raw) as Map<String, dynamic>;
      final rawEntries = data['entries'] as List<dynamic>?;
      if (rawEntries == null || rawEntries.isEmpty) return;

      final currentHasItems = entries.any(
        (e) => e['item']?.text.trim().isNotEmpty ?? false,
      );
      if (currentHasItems) return;

      if (!mounted) return;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Expanded(
                child: LiveTranslatedText(
                  'Unfinished bill found (${rawEntries.length} items)',
                ),
              ),
              TextButton(
                onPressed: () async {
                  // Clear the draft so it doesn't show again
                  try {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.remove(_draftKey);
                  } catch (_) {}
                  if (mounted) {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  }
                },
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.primaryNavy,
          duration: const Duration(seconds: 15),
          action: SnackBarAction(
            label: 'Restore',
            textColor: AppColors.brandEmeraldLight,
            onPressed: () {
              setState(() {
                for (final e in entries) {
                  e['item']?.dispose();
                  e['qty']?.dispose();
                  e['price']?.dispose();
                  e['gst']?.dispose();
                  e['barcode']?.dispose();
                }
                entries.clear();

                for (final item in rawEntries) {
                  final row = item as Map<String, dynamic>;
                  final itemCtrl = TextEditingController(
                    text: row['item']?.toString() ?? '',
                  );
                  final qtyCtrl = TextEditingController(
                    text: row['qty']?.toString() ?? '1',
                  );
                  final priceCtrl = TextEditingController(
                    text: row['price']?.toString() ?? '',
                  );
                  final gstCtrl = TextEditingController(
                    text: row['gst']?.toString() ?? '18',
                  );
                  final barcodeCtrl = TextEditingController(
                    text: row['barcode']?.toString() ?? '',
                  );
                  final discountCtrl = TextEditingController(
                    text: row['discount']?.toString() ?? '0',
                  );

                  itemCtrl.addListener(() {
                    calculateTotal();
                    _autoSaveBillDraft();
                  });
                  qtyCtrl.addListener(() {
                    calculateTotal();
                    _autoSaveBillDraft();
                  });
                  priceCtrl.addListener(() {
                    calculateTotal();
                    _autoSaveBillDraft();
                  });
                  discountCtrl.addListener(() {
                    calculateTotal();
                    _autoSaveBillDraft();
                  });

                  entries.add({
                    'item': itemCtrl,
                    'qty': qtyCtrl,
                    'price': priceCtrl,
                    'gst': gstCtrl,
                    'barcode': barcodeCtrl,
                    'discount': discountCtrl,
                  });
                }
                if (data['customer_name'] != null &&
                    customerNameController.text.isEmpty) {
                  customerNameController.text = data['customer_name']
                      .toString();
                }
                if (data['customer_phone'] != null &&
                    customerPhoneController.text.isEmpty) {
                  customerPhoneController.text = data['customer_phone']
                      .toString();
                }
                calculateTotal();
              });
              HapticFeedback.mediumImpact();
            },
          ),
        ),
      );
    } catch (e) {
      debugPrint('[DraftRecovery] Error offering draft recovery: $e');
    }
  }

  void _clearSaleInterface() {
    if (!mounted) return;

    unawaited(_clearBillDraft());
    PaymentDetectionService.isActiveSalesBill = false;
    unawaited(syncExpectedPaymentBill(null));
    setState(() {
      // 🛑 MEMORY LEAK PREVENTION: Dispose existing controllers before clearing list
      for (var entry in entries) {
        entry['item']?.dispose();
        entry['qty']?.dispose();
        entry['price']?.dispose();
        entry['gst']?.dispose();
        entry['barcode']?.dispose();
        entry['discount']?.dispose();
      entry['product_id']?.dispose();
      entry['catalog_price']?.dispose();
      }
      entries.clear(); // Explicitly clear after disposal

      customerPhoneController.clear();
      customerNameController.clear();
      _currentCustomerAddress = '';
      _borrowWaitingForCustomer = false;
      _paidAmount = 0;
      _cashTendered = 0;
      _pendingDetectedPaymentAmount = null;
      _paymentConfirmed = false;
      _cashierManualOverride = false;
      // FIX-UPI-LOOP: Reset to Cash mode on new bill so the UPI waiting UI doesn't
      // show immediately on blank bills. The shopkeeper can manually switch to UPI
      // or it will auto-switch when a real payment arrives for the new bill.
      _isOnlinePayment = false;
      // FIX-UPI-LOOP: Rotate session ID so the listener closure capturedSessionId
      // no longer matches, instantly discarding all stale LIKELY re-announce events.
      _billSessionId = DateTime.now().microsecondsSinceEpoch.toString();
      totalAmount = 0; // 🔴 FIX: Reset display amount to zero after save
      message = 'Transaction successfully recorded! ✅';

      // Re-initialize with a single fresh entry
      entries = [
        {
          'item': TextEditingController(),
          'qty': TextEditingController(text: '1'),
          'price': TextEditingController(),
          'gst': TextEditingController(text: '18'),
          'barcode': TextEditingController(),
          'discount': TextEditingController(text: '0'),
        },
      ];
    });
    unawaited(_loadPaymentConfig());
  }

  // â”€â”€ REFACTORED MODULES FOR SUBMISSION â”€â”€

  bool _validateSaleInputs(double total) {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (mounted)
        setState(() => message = 'Please fix errors before confirming.');
      return false;
    }

    final nonEmpty = entries
        .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
        .toList();
    if (nonEmpty.isEmpty) {
      if (mounted) setState(() => message = 'Please add at least one item.');
      return false;
    }

    // STRICT VALIDATION: No ₹0 or negative prices, and no zero quantity
    for (var entry in nonEmpty) {
      final price = double.tryParse(entry['price']?.text.trim() ?? '0') ?? 0;
      final qty = double.tryParse(entry['qty']?.text.trim() ?? '0') ?? 0;
      if (!price.isFinite || price <= 0) {
        if (mounted) {
          setState(
            () => message =
                'Item "${entry['item']?.text}" has no price! ₹0 sales are blocked.',
          );
        }
        return false;
      }
      if (!qty.isFinite || qty <= 0) {
        if (mounted) {
          setState(
            () =>
                message = 'Item "${entry['item']?.text}" has invalid quantity.',
          );
        }
        return false;
      }
      // The backend stores quantity at 3 decimals; a value that rounds to
      // zero (e.g. 0.0004) would be rejected at sync time. Catch it here.
      if (double.parse(qty.toStringAsFixed(3)) <= 0) {
        if (mounted) {
          setState(
            () => message =
                'Item "${entry['item']?.text}" quantity is too small to bill.',
          );
        }
        return false;
      }
    }

    return true;
  }

  List<Map<String, dynamic>> _getProcessedItems() {
    final namedEntries = entries
        .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
        .toList();
    // Use the exact same per-line money breakdown as calculateTotal() so the
    // invoice payload's discount_amount/line_total/total_with_tax match what
    // the cashier saw and what the backend will recompute.
    final money = _finalizeBillLines(
      namedEntries.map(_lineBaseAmounts).toList(),
      _schemeDiscount,
      withTax: _withTax,
    );
    return namedEntries.asMap().entries.map((pair) {
      final e = pair.value;
      final m = money[pair.key];
      final barcode = e['barcode']?.text.trim() ?? '';
      final rawName = e['item']?.text.trim() ?? '';
      final qty = m['qty']!;
      final price = m['price']!;
      final gstPct = m['gstRate']!;
      final lineTotal = m['taxable']!;
      final manualDiscountTotal = m['manualDiscount']!;
      final flashDiscountTotal = m['flashDiscount']!;
      final totalLineDiscount = m['discount']!;

      final discountReasons = <String>[];
      if (manualDiscountTotal > 0) {
        discountReasons.add('Manual Discount');
      }
      if (flashDiscountTotal > 0) {
        final salePct =
            _activeFlashSale?['discount_pct'] ??
            _activeFlashSale?['discount'] ??
            0;
        discountReasons.add('Special Discount: Flash Sale $salePct%');
      }
      if ((m['schemeShare'] ?? 0) > 0) {
        discountReasons.add('Scheme Discount');
      }

      // Resolve the saved line back to this shop's real catalogue record using
      // primary product_id or scanned barcode (never by product name alone).
      final entryProductId =
          int.tryParse(e['product_id']?.text.trim() ?? '') ?? 0;
      final normalizedBarcode = ProductSaleValidator.normalizeBarcode(barcode);
      final match = _knownProducts.firstWhere((p) {
        if (p['source'] == 'Sales History') return false;
        final pid = ProductSaleValidator.readProductId(p) ?? 0;
        if (entryProductId > 0) {
          return pid == entryProductId;
        }
        if (normalizedBarcode.isNotEmpty) {
          return ProductSaleValidator.collectProductBarcodes(p)
              .contains(normalizedBarcode);
        }
        return false;
      }, orElse: () => <String, dynamic>{});

      final bool hasIdentity = entryProductId > 0 || normalizedBarcode.isNotEmpty;
      final stockTracked = hasIdentity;
      final realProductId = entryProductId > 0
          ? entryProductId
          : (match.isNotEmpty ? ProductSaleValidator.readProductId(match) : null);
      final catalogPrice =
          double.tryParse(e['catalog_price']?.text.trim() ?? '') ??
          (match.isNotEmpty ? ProductSaleValidator.readCatalogPrice(match) : null);

      return {
        'product_name': rawName,
        'product_id': realProductId,
        'stock_tracked': stockTracked,
        'is_custom_item': !stockTracked,
        'barcode': normalizedBarcode.isNotEmpty ? normalizedBarcode : barcode,
        if (catalogPrice != null && catalogPrice > 0)
          'catalog_price': catalogPrice,
        'price': price.toString(),
        'qty': qty,
        'quantity': qty,
        'gst_percent': gstPct.toString(),
        'total_with_tax': m['totalWithTax'].toString(),
        'line_total': lineTotal,
        'discount_amount': totalLineDiscount,
        'discount_reason': discountReasons.join(' + '),
        'discount_source': flashDiscountTotal > 0 ? 'FLASH_SALE' : null,
        'original_unit_price': price,
        'item_index': entries.indexOf(e),
      };
    }).toList();
  }

  Future<int> _highestBackendBillSequence() async {
    try {
      final response = await ApiClient.getJson(
        '/api/invoices/next-bill-number',
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return 0;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        return int.tryParse(
              decoded['highest_bill_number']?.toString() ?? '0',
            ) ??
            0;
      }

      return 0;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Could not read backend bill sequence: $e');
      }
      return 0;
    }
  }

  Future<void> _primeBillNumberSequence() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
      final key = userId > 0 ? 'last_bill_number_$userId' : 'last_bill_number';
      final backendSequence = await _highestBackendBillSequence();
      if (!mounted || backendSequence <= 0) return;

      final currentSequence = prefs.getInt(key) ?? 0;
      if (backendSequence > currentSequence) {
        await prefs.setInt(key, backendSequence);
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not preload bill sequence: $error');
      }
    }
  }

  Future<String> _allocateNextBillNumber({bool reconcileBackend = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
    final key = userId > 0 ? 'last_bill_number_$userId' : 'last_bill_number';

    var current = prefs.getInt(key) ?? 0;

    // Reconcile local and backend invoice history. This prevents a cleared
    // app-data cache from resetting an established shop to BILL-0001.
    try {
      final sales = await LocalStorageService.loadSales();
      for (final raw in sales) {
        if (raw is! Map) continue;

        final rawBill =
            raw['bill_number'] ??
            raw['invoice_number'] ??
            raw['invoice_display_number'] ??
            '';
        final match = RegExp(
          r'BILL-(\d+)',
          caseSensitive: false,
        ).firstMatch(rawBill.toString());

        if (match != null) {
          current = math.max(current, int.tryParse(match.group(1) ?? '0') ?? 0);
        }
      }
    } catch (_) {}

    if (reconcileBackend) {
      current = math.max(current, await _highestBackendBillSequence());
    }

    // Calculate next number but do NOT persist it — caller persists on successful save
    final next = current + 1;

    return 'BILL-' + next.toString().padLeft(4, '0');
  }

  Future<void> _printOrOpenPrinterSetup({
    required String billNumber,
    required String customerName,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
    required double gstPercent,
  }) async {
    var connected = await PrinterService.isPrinterConnected();

    // Try the last successfully used printer before sending the owner to the
    // settings screen. This makes a single tap print immediately when the
    // printer is already paired and saved.
    if (!connected) {
      await PrinterService.autoConnect();
      connected = await PrinterService.isPrinterConnected();
    }

    if (connected && mounted) {
      await PrinterService.printBill(
        context: context,
        invoiceId: billNumber,
        customerName: customerName,
        items: items,
        totalAmount: totalAmount,
        gstPercent: gstPercent,
      );
      return;
    }

    if (!mounted) return;
    final connectedAfterSetup = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const PrinterSettingsPage(returnAfterConnect: true),
      ),
    );

    if (connectedAfterSetup == true && mounted) {
      await PrinterService.printBill(
        context: context,
        invoiceId: billNumber,
        customerName: customerName,
        items: items,
        totalAmount: totalAmount,
        gstPercent: gstPercent,
      );
    }
  }

  Future<bool> submitAllSales({bool isBorrow = false}) async {
    if (isLoading) return false;

    // FIX: isLoading used to only get set to true after two awaited calls
    // below (session check + loadSales). A fast double-tap on the bill
    // button could get a second call past the `if (isLoading) return false`
    // guard before the first call had set the flag, and since saleId is
    // generated fresh per call (microsecond timestamp), SaleService's
    // idempotency check — keyed by saleId — never saw them as duplicates.
    // Setting isLoading synchronously here, before any await, closes that
    // window: the second tap now sees isLoading == true immediately.
    setState(() {
      isLoading = true;
      message = 'Processing Transaction...';
    });

    // 🔧 FIX: Check local session validity (7-day timestamp check)
    // Note: ApiClient will handle auto-refresh on 401 errors automatically
    try {
      final tokenValid = await SessionManagementService.isTokenValid();
      if (!tokenValid) {
        if (kDebugMode) debugPrint('🔐 Session expired (older than 7 days)');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: LiveTranslatedText(
                '⚠️ Session expired. Please login again.',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        // FIX: reset the flag we now set up-front (see comment above), or
        // the bill button stays permanently disabled after this bounce.
        if (mounted) setState(() => isLoading = false);
        return false;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Session check error: $e');
      // Continue anyway - ApiClient will handle token refresh on 401
    }

    final totals = calculateTotal() as Map<String, dynamic>;
    final double grandTotal = (totals['total'] as num?)?.toDouble() ?? 0.0;

    if (!_validateSaleInputs(grandTotal)) {
      // FIX: reset isLoading here too — same reason as above.
      if (mounted) setState(() => isLoading = false);
      return false;
    }

    if (!await _validateStockAvailability()) {
      if (mounted) setState(() => isLoading = false);
      return false;
    }

    // First-sale celebration: detect if this is the first bill on this device/user.
    // (Helps D1→D7 retention; backend sync can happen later.)
    final bool isFirstSaleForThisShop =
        await LocalStorageService.getSalesCount() == 0;

    // Internal transaction id is separate from the customer-facing bill number.
    _draftSaleId ??= 'SALE_${DateTime.now().microsecondsSinceEpoch}';
    final saleId = _draftSaleId!;
    final billNumber = _draftBillNumber ?? await _allocateNextBillNumber();
    _draftBillNumber = billNumber;

    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
    final key = userId > 0 ? 'last_bill_number_$userId' : 'last_bill_number';
    final previousBillNumber = prefs.getInt(key) ?? 0;

    try {
      final items = _getProcessedItems();
      final paidAmountForSubmission = SalePaymentPolicy.resolvePaidAmount(
        totalAmount: (grandTotal as num).toDouble(),
        enteredPaidAmount: _paidAmount,
        isBorrow: isBorrow,
        isCashPayment: !_isOnlinePayment,
        paymentConfirmed: _paymentConfirmed,
      );
      final result = await SaleService.submitSale(
        saleId: saleId,
        items: items,
        grandTotal: (grandTotal as num).toDouble(),
        paidAmount: paidAmountForSubmission,
        customerName: customerNameController.text.trim(),
        customerPhone: customerPhoneController.text.trim(),
        customerAddress: _currentCustomerAddress,
        withTax: _withTax,
        totals: totals,
        paymentMethod: _isOnlinePayment
            ? 'Online'
            : 'Cash', // NEW: Pass payment type
        isBorrow: isBorrow, // NEW: Pass borrow flag to use correct endpoint
        invoiceNumber: billNumber,
        paymentEvidence: _cashierManualOverride
            ? 'cashier_manual_override'
            : (_paymentConfirmed ? 'detected_or_cash' : 'unconfirmed'),
      );

      // If it's a borrow sale, also create an invoice!
      if (isBorrow) {
        // Use the same customer-facing bill number for the credit invoice.
        final String invoiceNumber = billNumber;

        // Build product list string for invoice
        final String productList = items
            .map((e) {
              final qtyRaw = e['qty'];
              final qty = qtyRaw is num
                  ? qtyRaw
                  : double.tryParse(qtyRaw?.toString() ?? '1') ?? 1;
              return '${e['product_name']} ($qty x ₹${e['price']})';
            })
            .join(', ');

        // Due date from borrow selection
        final String dueDate = _selectedDueDate != null
            ? DateFormat('yyyy-MM-dd').format(_selectedDueDate!)
            : DateFormat(
                'yyyy-MM-dd',
              ).format(DateTime.now().add(const Duration(days: 7)));

        // Create invoice object
        final newInvoice = {
          'invoice_number': invoiceNumber,
          'product': productList,
          'customer_name': customerNameController.text.trim(),
          'customer_phone': customerPhoneController.text.trim(),
          'customer_address': _currentCustomerAddress,
          'total_amount': grandTotal,
          'paid_amount': 0.0,
          'due_date': dueDate,
          'status': 'UNPAID',
          'payment_status': 'UNPAID',
          'is_local': result['status'] != 'SYNCED',
          'business_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'sale_id': saleId,
        };

        // Save a local mirror; SaleService already attempted backend sync
        // above using the same saleId.
        final localInvoices = await LocalStorageService.loadLocalInvoices();
        localInvoices.removeWhere(
          (invoice) => invoice['invoice_number']?.toString() == invoiceNumber,
        );
        localInvoices.add(newInvoice);
        await LocalStorageService.saveLocalInvoices(localInvoices);

        if (kDebugMode)
          debugPrint(
            '✅ Borrow invoice mirror saved with canonical id $invoiceNumber',
          );
      }

      if (result['success'] == true) {
        // Local durable save is confirmed; the next sale gets a new number.
        _draftBillNumber = null;
        _hapticSuccess();
        // Capture bill-document values BEFORE _clearSaleInterface() resets
        // _paidAmount and clears the customer field — the success-dialog PDF
        // must reflect what was actually billed, not the blank next-bill form.
        final double billPaidAmount = paidAmountForSubmission;
        final String billCustomerName = customerNameController.text.trim();
        // ✅ CRITICAL: Reset loading BEFORE clearing interface so buttons re-enable
        if (mounted)
          setState(() {
            isLoading = false;
            message = '';
          });
        _clearSaleInterface();
        final bool cloudConfirmed = result['cloudConfirmed'] == true;
        final bool localSaved = result['localSaved'] == true;
        final bool retryQueued = result['retryQueued'] == true;
        if (mounted) {
          setState(() {
            message = cloudConfirmed
                ? 'Bill $billNumber is saved and synced to the cloud.'
                : (localSaved && retryQueued
                      ? 'Bill $billNumber is saved on this device. Cloud sync is pending and will retry automatically. Do not create this bill again.'
                      : 'Bill $billNumber was saved locally, but cloud sync is not confirmed. Check Saved Sales before retrying.');
          });
          if (!cloudConfirmed && localSaved && retryQueued) {
            unawaited(_watchSaleSyncStatus(saleId, billNumber));
          }
          // Confirm the local save by voice in the selected language.
          unawaited(
            GuidedVoiceService.instance.speakStep(
              'saleSaved',
              context.read<LanguageProvider>().locale.languageCode,
            ),
          );
        }

        // Browser downloads cannot use dart:io's local file path flow. Keep
        // sale completion non-modal on web so the bill screen remains usable.
        if (mounted && kIsWeb) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: LiveTranslatedText(
                cloudConfirmed
                    ? 'Bill $billNumber is saved and synced. You can continue billing.'
                    : 'Bill $billNumber is saved locally. Cloud sync is pending; do not create it again.',
              ),
              backgroundColor: cloudConfirmed
                  ? const Color(0xFF059669)
                  : const Color(0xFFD97706),
              duration: const Duration(seconds: 6),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else if (mounted) {
          // SHOW SUCCESS DIALOG WITH REAL BILL PDF
          final String shopName = _shopNameForDynamicQr ?? 'Retail Shop';
          final prefs2 = await SharedPreferences.getInstance();
          final shopPhone2 = prefs2.getString('shop_phone') ?? '';
          final shopAddress2 = prefs2.getString('location') ?? '';
          final gstNumber2 = prefs2.getString('gst_number') ?? '';

          // 📄 Generate real PDF bill
          String billFilePath = '';
          try {
            billFilePath = await BillGeneratorService.generateAndSaveBill(
              invoiceId: billNumber,
              shopName: shopName,
              shopPhone: shopPhone2,
              shopAddress: shopAddress2,
              gstNumber: gstNumber2,
              customerName: billCustomerName,
              items: items,
              totalAmount: grandTotal,
              paidAmount: billPaidAmount,
              withTax: _withTax,
            );
          } catch (e) {
            if (kDebugMode) debugPrint('⚠️ Bill PDF generation failed: $e');
          }

          final String qrData = billFilePath.isNotEmpty
              ? 'file://$billFilePath'
              : 'https://wa.me/?text=${Uri.encodeComponent("Bill for $saleId — ₹${grandTotal.toStringAsFixed(2)}")}';

          final String capturedBillPath = billFilePath;
          final String capturedCustomer = billCustomerName;

          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      cloudConfirmed
                          ? Icons.cloud_done_rounded
                          : Icons.phone_android_rounded,
                      color: cloudConfirmed
                          ? const Color(0xFF10B981)
                          : const Color(0xFFD97706),
                      size: 60,
                    ),
                    const SizedBox(height: 12),
                    LiveTranslatedText(
                      cloudConfirmed
                          ? 'Sale saved and synced!'
                          : 'Sale saved on this device',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (!cloudConfirmed) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(AppRadii.input),
                          border: Border.all(color: const Color(0xFFF59E0B)),
                        ),
                        child: LiveTranslatedText(
                          retryQueued
                              ? 'Cloud sync is pending. Retail Mind will retry automatically. Do not create this bill again.'
                              : 'Cloud sync is not confirmed yet. Check Saved Sales before retrying to avoid a duplicate bill.',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF92400E),
                            height: 1.35,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    if (isFirstSaleForThisShop) ...[
                      const SizedBox(height: 10),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.85, end: 1.0),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutBack,
                        builder: (context, value, child) {
                          return Transform.scale(scale: value, child: child);
                        },
                        child: Column(
                          children: [
                            Icon(
                              Icons.celebration_rounded,
                              color: const Color(0xFF6366F1),
                              size: 34,
                            ),
                            const SizedBox(height: 6),
                            LiveTranslatedText(
                              'Your shop is live!',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 2),
                            LiveTranslatedText(
                              'Great start — keep billing daily.',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    LiveTranslatedText(
                      'Bill No: ' + billNumber,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    if (capturedBillPath.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      LiveTranslatedText(
                        '✅ Bill PDF saved to Downloads/RetailMind',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: const Color(0xFF10B981),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),

                    // â”€â”€ QR CODE (points to actual PDF file) â”€â”€
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.indigo.withValues(alpha: 0.15),
                        ),
                        borderRadius: BorderRadius.circular(AppRadii.button),
                        color: Colors.indigo.withValues(alpha: 0.03),
                      ),
                      child: Column(
                        children: [
                          QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            size: 150.0,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Color(0xFF4338CA),
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Color(0xFF4338CA),
                            ),
                          ),
                          const SizedBox(height: 6),
                          LiveTranslatedText(
                            capturedBillPath.isNotEmpty
                                ? 'SCAN TO OPEN BILL PDF'
                                : 'SCAN FOR DIGITAL BILL',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                              color: const Color(0xFF4338CA),
                            ),
                          ),
                          LiveTranslatedText(
                            capturedBillPath.isNotEmpty
                                ? 'Real bill image generated ✍️“'
                                : 'WhatsApp message fallback',
                            style: GoogleFonts.poppins(
                              fontSize: 9,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // â”€â”€ SHARE BILL â”€â”€
                    if (capturedBillPath.isNotEmpty)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await BillGeneratorService.shareBill(
                              capturedBillPath,
                              customerName: capturedCustomer,
                              shopName: _shopNameForDynamicQr,
                            );
                          },
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: LiveTranslatedText(
                            'SHARE BILL (PDF / WhatsApp)',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadii.input,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),

                    // â”€â”€ PRINT â”€â”€
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await _printOrOpenPrinterSetup(
                            billNumber: billNumber,
                            customerName: capturedCustomer,
                            items: items,
                            totalAmount: grandTotal,
                            gstPercent: _withTax ? 18.0 : 0.0,
                          );
                        },
                        icon: const Icon(
                          Icons.print_rounded,
                          color: Color(0xFF10B981),
                          size: 18,
                        ),
                        label: LiveTranslatedText(
                          'PRINT RECEIPT',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF10B981)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.input),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      if (isBorrow) {
                        Navigator.pushReplacementNamed(context, '/invoices');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.input),
                      ),
                    ),
                    child: LiveTranslatedText(
                      'DONE',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Commit bill number to persistent storage after successful save
        await prefs.setInt(key, previousBillNumber + 1);
        if (userId <= 0) {
          await prefs.setInt('last_bill_number', previousBillNumber + 1);
        }
        _draftSaleId = null;

        return true;
      } else {
        final errorCode = result['error']?.toString() ?? 'UNKNOWN_ERROR';
        if (errorCode == 'SYNC_NOT_CONFIRMED') {
          if (mounted) {
            setState(() {
              isLoading = false;
              message =
                  '⚠️ Sale saved on this device, but cloud sync is not confirmed yet. Do not create another bill; it will retry automatically.';
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: LiveTranslatedText(
                  '⚠️ Sale saved locally. Server confirmation is pending — do not bill this customer again.',
                ),
                backgroundColor: Color(0xFFD97706),
                duration: Duration(seconds: 6),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return false;
        }
        final validationMsg = (result['message'] ?? '').toString().trim();
        await prefs.setInt(key, previousBillNumber);
        if (userId <= 0) {
          await prefs.setInt('last_bill_number', previousBillNumber);
        }
        _draftBillNumber = null;
        if (mounted) {
          final displayMsg = validationMsg.isNotEmpty
              ? validationMsg
              : 'Sale validation failed ($errorCode). Check item identity, barcode, stock, and price.';
          setState(() {
            isLoading = false;
            message = displayMsg;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            _styledSnackBar(displayMsg, isError: true),
          );
        }
        return false;
      }
    } catch (e) {
      // Roll back bill number on failure to prevent gaps in sequence
      await prefs.setInt(key, previousBillNumber);
      if (userId <= 0) {
        await prefs.setInt('last_bill_number', previousBillNumber);
      }
      _draftBillNumber = null;

      if (mounted) {
        final lowerError = e.toString().toLowerCase();
        setState(() {
          isLoading = false;
          message = lowerError.contains('insufficient_stock')
              ? 'There is not enough recorded stock for one or more items. Check stock and try again.'
              : 'The sale could not be confirmed. Check Saved Sales and sync status before trying again to avoid a duplicate bill.';
        });
      }
      if (kDebugMode) debugPrint('Sale submission failed: $e');
      return false;
    }
  }

  Future<void> _watchSaleSyncStatus(String saleId, String billNumber) async {
    // Sync happens in the durable background queue. Only show "synced" when
    // the local sale record has actually been marked as synced by that worker.
    for (var attempt = 0; attempt < 6; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted) return;
      try {
        final sales = await LocalStorageService.loadSales();
        for (final raw in sales) {
          if (raw is! Map) continue;
          final id = (raw['sale_id'] ?? raw['id'] ?? '').toString();
          final invoice = (raw['invoice_number'] ?? raw['bill_number'] ?? '')
              .toString();
          if (id != saleId && invoice != billNumber) continue;
          final status = (raw['sync_status'] ?? raw['status'] ?? '')
              .toString()
              .toLowerCase();
          if (raw['is_synced'] == true ||
              raw['pending_sync'] == false ||
              status == 'synced' ||
              status == 'complete' ||
              status == 'completed') {
            if (mounted) {
              setState(
                () => message =
                    'Bill $billNumber is saved and synced to the cloud.',
              );
            }
            return;
          }
        }
      } catch (error) {
        if (kDebugMode)
          debugPrint('Could not refresh sale sync status: $error');
      }
    }

    if (mounted) {
      setState(() {
        message =
            'Bill $billNumber is still saved on this device, but cloud sync has not been confirmed. Do not create this bill again. Open Sync Status and retry if this continues.';
      });
    }
  }

  Future<void> borrowSale() async {
    if (isLoading) return;

    final rawPhone = customerPhoneController.text.trim();
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final normalizedPhone = digits.startsWith('91') && digits.length == 12
        ? digits.substring(2)
        : digits;

    if (normalizedPhone.length != 10 ||
        !RegExp(r'^[6-9][0-9]{9}$').hasMatch(normalizedPhone)) {
      if (!mounted) return;
      _borrowWaitingForCustomer = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LiveTranslatedText(
            '⚠️ Customer phone number is required to record the borrow.',
          ),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _showQuickAddCustomer();
      return;
    }

    if (customerPhoneController.text.trim() != normalizedPhone && mounted) {
      setState(() => customerPhoneController.text = normalizedPhone);
    }

    final totals = calculateTotal() as Map<String, dynamic>;
    final grandTotal = totals['total'] ?? 0.0;

    // 🔵 BORROW LIMIT: Check if customer already has 2 or more unpaid/partial borrows
    final phone = customerPhoneController.text.trim();
    final List<dynamic> history = await LocalStorageService.loadSales();

    final pendingBorrows = history.where((s) {
      if (s['customer_phone']?.toString().trim() != phone) return false;
      final status = s['payment_status']?.toString().toUpperCase() ?? 'PAID';
      return status == 'UNPAID' || status == 'PARTIAL';
    }).toList();

    if (pendingBorrows.length >= 2) {
      double totalDueAmount = 0;
      for (var b in pendingBorrows) {
        double total = double.tryParse(b['total']?.toString() ?? '0') ?? 0;
        double paid = double.tryParse(b['paid_amount']?.toString() ?? '0') ?? 0;
        totalDueAmount += (total - paid);
      }

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
              const SizedBox(width: 10),
              LiveTranslatedText(
                'Borrow Limit Exceeded!',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LiveTranslatedText(
                'This customer already has ${pendingBorrows.length} pending borrows.',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const LiveTranslatedText('Outstanding Balance:'),
                        LiveTranslatedText(
                          '₹${totalDueAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const LiveTranslatedText(
                'Please ask the customer to settle their duo before allowing new borrows.',
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
              ),
              child: const LiveTranslatedText('OK'),
            ),
          ],
        ),
      );
      return;
    }

    // ————————————————————————————————————————————————————————————————————————————————
    // 3. Confirm with user
    if (_selectedDueDate == null) {
      _selectedDueDate = DateTime.now().add(const Duration(days: 7));
      _dueDateController.text = DateFormat(
        'yyyy-MM-dd',
      ).format(_selectedDueDate!);
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: LiveTranslatedText(
          'Record as Borrow?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: LiveTranslatedText(
          'This sale will be marked as UNPAID and listed in Invoices with a due date of ${_dueDateController.text}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LiveTranslatedText('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
            ),
            child: const LiveTranslatedText('CONFIRM BORROW'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() {
        _isOnlinePayment = false;
      });
      await submitAllSales(isBorrow: true);
    }
  }

  Future<void> _speakSaleGuideOncePerAccount() async {
    try {
      final alreadyHeard =
          await ScopedSharedPreferences.getBool('sale_voice_guidance_seen') ??
          false;
      if (alreadyHeard || !mounted) return;
      await ScopedSharedPreferences.setBool('sale_voice_guidance_seen', true);
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      await GuidedVoiceService.instance.speakStep(
        'sale',
        context.read<LanguageProvider>().locale.languageCode,
      );
    } catch (_) {
      // Voice guidance is optional; never interrupt sale entry if unavailable.
    }
  }

  // One stable bill number is shared by preview, save, print and share.
  String? _draftBillNumber;
  final GlobalKey _billKey = GlobalKey();

  Future<void> generateBill() async {
    if (!_formKey.currentState!.validate()) {
      setState(
        () => message =
            'Please fix errors (like missing prices) before generating bill.',
      );
      return;
    }

    // 🔒 DATA VALIDATION: Validate data before generating bill
    final dataValid = _validateSaleData();
    if (!dataValid) {
      return; // Validation failed, error message already set
    }

    final totals = calculateTotal() as Map<String, dynamic>;
    final double freshTotal = totals['total'] ?? 0.0;

    if (entries.isEmpty || freshTotal == 0) {
      setState(
        () => message = 'Please add at least one product to generate bill',
      );
      return;
    }

    setState(() {
      message = '';
    });

    final customerPhone = customerPhoneController.text.trim();

    setState(() {
      message = '';
      isLoading = true;
    });

    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Load registered shop details
    final prefs = await SharedPreferences.getInstance();
    final shopName = prefs.getString('shop_name') ?? 'My Shop';
    final shopPhone = prefs.getString('phone') ?? '';
    final shopLocation = prefs.getString('location') ?? '';
    final shopType = prefs.getString('shop_type') ?? '';
    final shopEmail = prefs.getString('email') ?? '';
    final shopLogo = prefs.getString('logo_base64');

    // The backend sequence is preloaded while the user fills in the form.
    // Keep preview generation local so a slow connection cannot delay it.
    late final String nextBillNo;
    try {
      nextBillNo =
          _draftBillNumber ??
          await _allocateNextBillNumber(reconcileBackend: false);
      _draftBillNumber = nextBillNo;
    } catch (error) {
      if (mounted) {
        setState(() {
          isLoading = false;
          message = 'Could not allocate a bill number. Please retry. $error';
        });
      }
      return;
    }

    // snapshot entry data before dialog
    final processedSnapshot = _getProcessedItems();
    final snapshot = entries
        .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
        .map((e) {
          final rawName = e['item']?.text ?? '';
          final barcode = e['barcode']?.text ?? '';
          final qty = double.tryParse(e['qty']?.text ?? '0') ?? 0.0;
          final price = double.tryParse(e['price']?.text ?? '0') ?? 0.0;
          final gstPercent = double.tryParse(e['gst']?.text ?? '18') ?? 18.0;

          String displayName = rawName;
          if (barcode.isNotEmpty && rawName.endsWith('_$barcode')) {
            displayName = rawName.substring(
              0,
              rawName.length - barcode.length - 1,
            );
          } else if (rawName.contains('_')) {
            String lastPart = rawName.split('_').last;
            if (lastPart == barcode) {
              displayName = rawName.substring(0, rawName.lastIndexOf('_'));
            }
          }
          displayName = AnalyticsEngine.formatProductName(displayName);

          double originalPrice = price;
          double discount = 0.0;

          // Attempt to look up the source dataset for this item for true analytics
          if (barcode.isNotEmpty &&
              _globalProductDataset.containsKey(barcode)) {
            final productData = _globalProductDataset[barcode];
            if (productData != null) {
              final double srcPrice =
                  double.tryParse(productData['price'].toString()) ?? price;
              if (srcPrice > price) {
                originalPrice = srcPrice;
                discount = srcPrice - price;
              }
            }
          }

          final processedIndex = entries.indexWhere(
            (entry) => identical(entry, e),
          );
          final processedItem =
              processedIndex >= 0 && processedIndex < processedSnapshot.length
              ? processedSnapshot[processedIndex]
              : <String, dynamic>{};
          final lineDiscount =
              double.tryParse(
                processedItem['discount_amount']?.toString() ?? '0',
              ) ??
              0;
          final discountPerUnit = qty > 0 ? lineDiscount / qty : 0;

          return {
            'item': displayName,
            'qty': qty,
            'price': price,
            'gstPercent': gstPercent,
            'barcode': barcode,
            'originalPrice': math.max(originalPrice, price + discountPerUnit),
            'discount': discountPerUnit,
            'discountReason':
                processedItem['discount_reason']?.toString() ?? '',
          };
        })
        .toList();

    setState(() => isLoading = false);
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _BillImageDialog(
        billKey: _billKey,
        onPrint: (gstPercent) => _printBluetooth(
          billNumber: nextBillNo,
          billItems: snapshot,
          billTotal: freshTotal,
          gstPercent: gstPercent,
          customerName: customerNameController.text.trim(),
        ),
        snapshot: snapshot,
        totalAmount: freshTotal,
        billNumber: nextBillNo,
        dateStr: dateStr,
        timeStr: timeStr,
        paymentMode: _isOnlinePayment ? 'Online / UPI' : 'Cash / Offline',
        shopName: shopName,
        shopPhone: shopPhone,
        shopLocation: shopLocation,
        shopType: shopType,
        shopEmail: shopEmail,
        shopLogo: shopLogo,
        customerPhone: customerPhone,
      ),
    );
  }

  // ── Build bottom button widget ──
  Widget _buildBottomButton({
    required String label,
    required IconData icon,
    required Color color,
    required bool isEnabled,
    required bool isLoading,
    VoidCallback? onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 50,
      decoration: BoxDecoration(
        color: isEnabled ? color : const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(14),
        boxShadow: isEnabled
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                Icon(
                  icon,
                  color: isEnabled ? Colors.white : const Color(0xFF9CA3AF),
                  size: 18,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: LiveTranslatedText(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isEnabled ? Colors.white : const Color(0xFF9CA3AF),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // â”€â”€ Build â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  Widget build(BuildContext context) {
    // Determine whether the Generate Bill CTA is currently active
    final bool billReady =
        totalAmount > 0 && (_paymentConfirmed || !_isOnlinePayment);
    final compactBottomLayout = MediaQuery.sizeOf(context).width < 480;
    final totalDisplay = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LiveTranslatedText(
          'TOTAL',
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF9CA3AF),
            letterSpacing: 1.2,
          ),
        ),
        LiveTranslatedText(
          '₹${totalAmount.toStringAsFixed(0)}',
          style: GoogleFonts.spaceMono(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF111827),
          ),
        ),
      ],
    );
    final saveSalesButton = KeyedSubtree(
      key: _saveCoachKey,
      child: _buildBottomButton(
        label: 'Save Sales',
        icon: Icons.save_rounded,
        color: const Color(0xFF10B981),
        isEnabled: totalAmount > 0 && !isLoading && billReady,
        isLoading: isLoading,
        onTap: (isLoading || !billReady) ? null : submitAllSales,
      ),
    );
    final generateBillButton = _buildBottomButton(
      label: 'Generate Bill',
      icon: Icons.receipt_long_rounded,
      color: const Color(0xFF4F46E5),
      isEnabled: totalAmount > 0 && !isLoading && billReady,
      isLoading: false,
      onTap: (isLoading || !billReady) ? null : generateBill,
    );
    final borrowButton = _buildBottomButton(
      label: isLoading
          ? 'Recording...'
          : (_borrowWaitingForCustomer ? 'Record Borrow' : 'Borrow'),
      icon: Icons.assignment_late_rounded,
      color: const Color(0xFF8B5CF6),
      isEnabled: !isLoading,
      isLoading: isLoading,
      onTap: isLoading ? null : borrowSale,
    );

    return Stack(
      children: [
        Scaffold(
          extendBodyBehindAppBar: false,
          backgroundColor: const Color(0xFFF8F9FC),
          appBar: _buildAppBar(),
          // â”€â”€ Sticky bottom action bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          bottomSheet: Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(context).viewInsets.bottom > 0
                  ? 12
                  : MediaQuery.of(context).padding.bottom + 12,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: const Color(0xFFE5E7EB))),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: compactBottomLayout
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      totalDisplay,
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            saveSalesButton,
                            const SizedBox(height: AppSpacing.xs),
                            generateBillButton,
                            if (totalAmount > 0) ...[
                              const SizedBox(height: AppSpacing.xs),
                              borrowButton,
                            ],
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          // â”€â”€ Total amount display â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LiveTranslatedText(
                                'TOTAL',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF9CA3AF),
                                  letterSpacing: 1.2,
                                ),
                              ),
                              LiveTranslatedText(
                                '₹${totalAmount.toStringAsFixed(0)}',
                                style: GoogleFonts.spaceMono(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF111827),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          // â”€â”€ First row buttons: Save Sales + Generate Bill â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildBottomButton(
                                        label: 'Save Sales',
                                        icon: Icons.save_rounded,
                                        color: const Color(0xFF10B981),
                                        isEnabled:
                                            totalAmount > 0 &&
                                            !isLoading &&
                                            billReady,
                                        isLoading: isLoading,
                                        onTap: (isLoading || !billReady)
                                            ? null
                                            : submitAllSales,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: _buildBottomButton(
                                        label: 'Generate Bill',
                                        icon: Icons.receipt_long_rounded,
                                        color: const Color(0xFF4F46E5),
                                        isEnabled:
                                            totalAmount > 0 &&
                                            !isLoading &&
                                            billReady,
                                        isLoading: false,
                                        onTap: (isLoading || !billReady)
                                            ? null
                                            : generateBill,
                                      ),
                                    ),
                                  ],
                                ),
                                if (totalAmount > 0) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  _buildBottomButton(
                                    label: isLoading
                                        ? 'Recording...'
                                        : (_borrowWaitingForCustomer
                                              ? 'Record Borrow'
                                              : 'Borrow'),
                                    icon: Icons.assignment_late_rounded,
                                    color: const Color(0xFF8B5CF6),
                                    isEnabled: !isLoading,
                                    isLoading: isLoading,
                                    onTap: isLoading ? null : borrowSale,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          body: SafeArea(
            child: Stack(
              children: [
                SingleChildScrollView(
                  // Extra bottom padding so sticky bar doesn't cover content
                  padding: EdgeInsets.fromLTRB(
                    14,
                    8,
                    14,
                    compactBottomLayout ? (totalAmount > 0 ? 250 : 190) : 90,
                  ),
                  child: Column(
                    children: [
                      _buildTotalCard(),
                      const SizedBox(height: 12),
                      _buildFormCard(),
                    ],
                  ),
                ),
                // ✨ Barcode Scan Flash Effect
                if (_scanFlashOpacity > 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _scanFlashOpacity,
                        duration: const Duration(milliseconds: 300),
                        child: Container(
                          color: Colors.green.withValues(alpha: 0.3),
                        ),
                      ),
                    ),
                  ),
                if (_isListening)
                  Positioned.fill(
                    child: AnimatedOpacity(
                      opacity: 1.0,
                      duration: const Duration(milliseconds: 300),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.85),
                              Colors.black.withValues(alpha: 0.95),
                            ],
                          ),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Animated mic with multiple pulsing circles
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  for (int i = 0; i < 3; i++)
                                    AnimatedBuilder(
                                      animation: _voicePulseControllers[i],
                                      builder: (context, child) {
                                        final value =
                                            _voicePulseControllers[i].value;
                                        return Transform.scale(
                                          scale: 1.0 + (i * 0.3 * value),
                                          child: Opacity(
                                            opacity: 1.0 - value,
                                            child: Container(
                                              width: 100,
                                              height: 100,
                                              decoration: BoxDecoration(
                                                color: const Color(
                                                  0xFF6366F1,
                                                ).withValues(alpha: 0.3),
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: const Color(
                                                    0xFF6366F1,
                                                  ).withValues(alpha: 0.6),
                                                  width: 3,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  // Main mic container
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF6366F1),
                                          Color(0xFF4F46E5),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF6366F1,
                                          ).withValues(alpha: 0.5),
                                          blurRadius: 30,
                                          spreadRadius: 5,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.mic_rounded,
                                      color: Colors.white,
                                      size: 50,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF4F46E5,
                                  ).withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF2DD4BF,
                                    ).withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    LiveVoiceEqualizer(
                                      active: true,
                                      barCount: 7,
                                      maxHeight: 20,
                                      minHeight: 5,
                                      barWidth: 3,
                                      spacing: 2.8,
                                      primaryColor: Color(0xFF2DD4BF),
                                      secondaryColor: Color(0xFF818CF8),
                                    ),
                                    SizedBox(width: 10),
                                    LiveTranslatedText(
                                      'AI LIVE DETECTING ITEMS',
                                      style: TextStyle(
                                        color: Color(0xFF99F6E4),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              // Detected text display
                              Container(
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width - 60,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    width: 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    LiveTranslatedText(
                                      _lastWords.isEmpty
                                          ? 'Listening...'
                                          : '"$_lastWords"',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: _lastWords.isEmpty ? 20 : 26,
                                        fontWeight: FontWeight.w700,
                                        height: 1.3,
                                      ),
                                    ),
                                    if (_lastWords.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _voiceConfidence > 0.7
                                              ? const Color(
                                                  0xFF10B981,
                                                ).withValues(alpha: 0.2)
                                              : Colors.orange.withValues(
                                                  alpha: 0.2,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: LiveTranslatedText(
                                          'Confidence: ${(_voiceConfidence * 100).toStringAsFixed(0)}%',
                                          style: GoogleFonts.poppins(
                                            color: _voiceConfidence > 0.7
                                                ? const Color(0xFF10B981)
                                                : Colors.orange,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 50),
                              // Stop button
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.red.withValues(alpha: 0.3),
                                      blurRadius: 15,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: ElevatedButton.icon(
                                  onPressed: _stopListening,
                                  icon: const Icon(
                                    Icons.stop_rounded,
                                    size: 20,
                                  ),
                                  label: LiveTranslatedText(
                                    'STOP LISTENING',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.redAccent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Tip text
                              LiveTranslatedText(
                                'Speak your order clearly, e.g., "2 kg rice 100"',
                                style: GoogleFonts.poppins(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_showFirstSaleCoach)
          FirstSaleCoachOverlay(
            steps: [
              FirstSaleCoachStep(
                targetKey: _productCoachKey,
                title: 'Add a product',
                body: 'Type the name, or scan the barcode.',
              ),
              FirstSaleCoachStep(
                targetKey: _voiceCoachKey,
                title: 'Say it instead',
                body: 'Tap the mic and say the product name.',
              ),
              FirstSaleCoachStep(
                targetKey: _saveCoachKey,
                title: 'Save the bill',
                body: 'When items are added, tap Save Sales.',
              ),
            ],
            onFinished: () {
              unawaited(TutorialService.completeFirstSaleCoach());
              if (mounted) setState(() => _showFirstSaleCoach = false);
            },
          ),
      ],
    );
  }

  // â”€â”€ AppBar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _toggleSaleGuidance() {
    final voice = GuidedVoiceService.instance;
    if (voice.isSpeaking) {
      unawaited(voice.stop());
      return;
    }
    final languageCode = context.read<LanguageProvider>().locale.languageCode;
    unawaited(voice.speakStep('sale', languageCode));
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: LiveTranslatedText(
        AppLocalizations.of(context).addSale,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: 18,
          color: Colors.white,
        ),
      ),
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF4F46E5), // Dashboard Indigo
        ),
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      leading: _AppBarIconBtn(
        icon: Icons.arrow_back_ios_new_rounded,
        onTap: () {
          final nav = Navigator.of(context);
          if (nav.canPop()) {
            nav.pop();
          } else {
            nav.pushReplacementNamed('/dashboard');
          }
        },
      ),
      actions: [
        _AppBarIconBtn(
          icon: _posHighContrast ? Icons.contrast : Icons.contrast_outlined,
          tooltip: 'Counter contrast',
          onTap: _togglePosContrast,
        ),
        _AppBarIconBtn(
          icon: Icons.record_voice_over_rounded,
          tooltip: 'Listen to sale steps',
          onTap: _toggleSaleGuidance,
        ),
        _buildLanguageSwitcher(),
        _AppBarIconBtn(
          icon: Icons.barcode_reader,
          tooltip: 'Quick Scan Product',
          onTap: _scanProductCode,
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }

  Widget _buildLanguageSwitcher() {
    final langProvider = Provider.of<LanguageProvider>(context);
    return PopupMenuButton<String>(
      icon: const Icon(Icons.translate_rounded, color: Colors.white, size: 22),
      tooltip: 'Screen language & voice input',
      onSelected: (value) async {
        if (value.startsWith('ui:')) {
          langProvider.setLanguage(value.substring(3));
          return;
        }
        if (value.startsWith('stt:')) {
          final lang = value.substring(4);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('payment_sound_lang', lang);
          if (mounted) setState(() => _paymentSoundLang = lang);
          PaymentAnnouncementService().testAnnouncement(lang);
        }
      },
      itemBuilder: (context) {
        return <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            enabled: false,
            child: LiveTranslatedText(
              'Screen language',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey,
              ),
            ),
          ),
          ...LanguageProvider.languages.map((l) {
            return PopupMenuItem<String>(
              value: 'ui:${l['code']}',
              child: LiveTranslatedText('${l['nativeName']} (${l['name']})'),
            );
          }),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            enabled: false,
            child: LiveTranslatedText(
              'Voice bill (speech-to-text)',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey,
              ),
            ),
          ),
          const PopupMenuItem(
            value: 'stt:en-US',
            child: LiveTranslatedText('English'),
          ),
          const PopupMenuItem(
            value: 'stt:te-IN',
            child: LiveTranslatedText('Telugu'),
          ),
          const PopupMenuItem(
            value: 'stt:hi-IN',
            child: LiveTranslatedText('Hindi'),
          ),
          const PopupMenuItem(
            value: 'stt:ta-IN',
            child: LiveTranslatedText('Tamil'),
          ),
          const PopupMenuItem(
            value: 'stt:kn-IN',
            child: LiveTranslatedText('Kannada'),
          ),
          const PopupMenuItem(
            value: 'stt:ml-IN',
            child: LiveTranslatedText('Malayalam'),
          ),
          const PopupMenuItem(
            value: 'stt:mr-IN',
            child: LiveTranslatedText('Marathi'),
          ),
          const PopupMenuItem(
            value: 'stt:bn-IN',
            child: LiveTranslatedText('Bengali'),
          ),
        ];
      },
    );
  }

  // â”€â”€ Background orbs â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  // Placeholder removed for performance

  // â”€â”€ Total card â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _buildTotalCard() {
    // Use the canonical totals maintained by calculateTotal() — recomputing
    // here previously ignored discounts and unnamed-row filtering, so the
    // breakdown could disagree with the billed total.
    final double subtotalCalc = totalSubtotal;
    final double totalGstCalc = totalCgst + totalSgst;
    final double cgst = totalCgst;
    final double sgst = totalSgst;
    final int itemCount = entries
        .where((e) => e['item']?.text.trim().isNotEmpty ?? false)
        .length;
    final remainingDue = math.max(0.0, totalAmount - _paidAmount).toDouble();

    return Container(
      padding: AppSpacing.paddingSm,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // â”€â”€ Header row â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Row(
            children: [
              Container(
                padding: AppSpacing.paddingXs,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.receipt,
                  color: Color(0xFF4F46E5),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              LiveTranslatedText(
                'BILL SUMMARY',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF6B7280),
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              // GST status chip
              GestureDetector(
                onTap: () {
                  setState(() => _withTax = !_withTax);
                  calculateTotal();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _withTax
                        ? const Color(0xFF10B981).withValues(alpha: 0.1)
                        : const Color(0xFFEF4444).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _withTax
                          ? const Color(0xFF10B981).withValues(alpha: 0.4)
                          : const Color(0xFFEF4444).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _withTax ? Icons.check_circle : Icons.cancel,
                        size: 11,
                        color: _withTax
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 4),
                      LiveTranslatedText(
                        _withTax ? 'GST ON' : 'GST OFF',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _withTax
                              ? const Color(0xFF059669)
                              : const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // â”€â”€ Primary metric: Grand Total â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AnimatedBuilder(
                animation: _totalPulse,
                builder: (_, __) => LiveTranslatedText(
                  '₹${totalAmount.toStringAsFixed(0)}',
                  style: GoogleFonts.spaceMono(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF111827),
                  ),
                ),
              ),
              if (_paidAmount > 0) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: LiveTranslatedText(
                    _paymentConfirmed
                        ? 'PAID'
                        : 'DUE ₹${remainingDue.toStringAsFixed(0)}',
                    style: GoogleFonts.spaceMono(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'Received',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFF6B7280),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        '₹${_paidAmount.toStringAsFixed(2)}',
                        style: GoogleFonts.spaceMono(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 34, color: const Color(0xFFE5E7EB)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'Still to pay',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFF6B7280),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        '₹${remainingDue.toStringAsFixed(2)}',
                        style: GoogleFonts.spaceMono(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: remainingDue > 0
                              ? const Color(0xFFB45309)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_pendingDetectedPaymentAmount != null) ...[
            const SizedBox(height: AppSpacing.xs),
            LiveTranslatedText(
              'Detected ₹${_pendingDetectedPaymentAmount!.toStringAsFixed(2)} — verifying; not counted as received yet.',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: const Color(0xFF92400E),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 12),
          // â”€â”€ Compact metadata row â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Row(
            children: [
              _MetaChip(icon: Icons.inventory_2, label: '$itemCount Items'),
              const SizedBox(width: AppSpacing.xs),
              if (_withTax && totalGstCalc > 0)
                _MetaChip(
                  icon: Icons.percent_rounded,
                  label: 'GST ₹${totalGstCalc.toStringAsFixed(0)}',
                ),
              if (_schemeDiscount > 0 || _flashSaleDiscount > 0) ...[
                const SizedBox(width: AppSpacing.xs),
                if (_schemeDiscount > 0)
                  _MetaChip(
                    icon: Icons.local_offer_rounded,
                    label: 'Scheme: -₹${_schemeDiscount.toStringAsFixed(0)}',
                    color: const Color(0xFF10B981),
                  ),
                if (_flashSaleDiscount > 0)
                  _MetaChip(
                    icon: Icons.flash_on_rounded,
                    label: 'Flash: -₹${_flashSaleDiscount.toStringAsFixed(0)}',
                    color: const Color(0xFFFF6B6B),
                  ),
              ],
            ],
          ),
          if (_withTax && subtotalCalc > 0) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF3F4F6)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TaxRow(
                  label: 'Subtotal',
                  value: '₹${subtotalCalc.toStringAsFixed(0)}',
                  isLight: true,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TaxRow(
                  label: 'CGST',
                  value: '₹${cgst.toStringAsFixed(0)}',
                  color: const Color(0xFF6366F1),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TaxRow(
                  label: 'SGST',
                  value: '₹${sgst.toStringAsFixed(0)}',
                  color: const Color(0xFF6366F1),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDueDate ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF6366F1)),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      if (mounted) {
        setState(() {
          _selectedDueDate = picked;
          _dueDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        });
      }
    }
  }

  void _lookupCustomer(String phone) async {
    if (phone.length < 10) return;
    final prefs = await SharedPreferences.getInstance();
    final _scopeEmailC1 = prefs.getString('email') ?? 'default';
    final raw =
        prefs.getString('local_customers_$_scopeEmailC1') ??
        prefs.getString('local_customers') ??
        '[]';
    final List<dynamic> customers = json.decode(raw);
    for (var c in customers) {
      if (c['phone'] == phone.trim()) {
        setState(() {
          customerNameController.text = c['name'] ?? '';
          _currentCustomerAddress = c['address']?.toString() ?? '';
        });
        _checkPendingDuesAlert(phone.trim(), c['name'] ?? '');
        break;
      }
    }
  }

  Future<void> _checkPendingDuesAlert(String phone, String name) async {
    if (phone.isEmpty) return;
    final List<dynamic> history = await LocalStorageService.loadSales();

    final pendingBorrows = history.where((tx) {
      return (tx['phone'] == phone || tx['phone_number'] == phone) &&
          tx['payment_status'] == 'PENDING';
    }).toList();
    if (pendingBorrows.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: LiveTranslatedText(
            'Alert: Customer has ${pendingBorrows.length} pending borrows',
          ),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _saveCustomerToBackend(
    String name,
    String phone,
    String address,
  ) async {
    final token = await SecureTokenStorage.getToken() ?? '';
    final prefs =
        await SharedPreferences.getInstance(); // 🔧 Added: Initialize prefs for local storage

    try {
      // If online, sync immediately
      if (token.isNotEmpty) {
        if (kDebugMode) debugPrint('📤 Syncing customer to backend: $name');

        final response = await ApiClient.postJson(
          ApiClient.customersPrefix,
          {
            'name': name,
            'phone': phone,
            'address': address,
            'email': '', // Optional
          },
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200 || response.statusCode == 201) {
          if (kDebugMode) debugPrint('✅ Customer synced to backend!');

          // Also save backend ID locally for future reference
          try {
            final backendData = json.decode(response.body);
            final email = prefs.getString('email') ?? 'default';
            final customers = json.decode(
              prefs.getString('local_customers_$email') ?? '[]',
            );
            for (var c in customers) {
              if (c['phone'] == phone) {
                c['backend_id'] =
                    backendData['id'] ?? backendData['customer_id'];
                break;
              }
            }
            await prefs.setString(
              'local_customers_$email',
              json.encode(customers),
            );
          } catch (e) {
            if (kDebugMode) debugPrint('Note: Could not save backend ID: $e');
          }
        } else {
          if (kDebugMode)
            debugPrint(
              '⚠️ Backend returned ${response.statusCode}, queued for later',
            );
          _queueOfflineAction('save_customer', {
            'name': name,
            'phone': phone,
            'address': address,
          });
        }
      } else {
        if (kDebugMode) debugPrint('📵 Offline mode - queued customer save');
        _queueOfflineAction('save_customer', {
          'name': name,
          'phone': phone,
          'address': address,
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Could not sync to backend, queued: $e');
      _queueOfflineAction('save_customer', {
        'name': name,
        'phone': phone,
        'address': address,
      });
    }
  }

  // 🔴 OFFLINE QUEUE: Queue actions when backend unavailable
  Future<void> _queueOfflineAction(
    String action,
    Map<String, dynamic> data,
  ) async {
    try {
      // Use new SyncQueueManager with cleanup and size limiting
      await SyncQueueManager.enqueue(action, data);
      if (kDebugMode) debugPrint('📋 Queued: $action - Will sync when online');
    } catch (e) {
      if (kDebugMode) debugPrint('âŒ Error queueing action: $e');
    }
  }

  // â”€â”€ Form card â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Widget _buildFormCard() {
    final remainingDue = math.max(0.0, totalAmount - _paidAmount).toDouble();

    return GlassContainer(
      padding: const EdgeInsets.all(18),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // â”€â”€ Form Header â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            Row(
              children: [
                Container(
                  padding: AppSpacing.paddingXs,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.shopping_cart_checkout,
                    color: Color(0xFF4F46E5),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'PRODUCTS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF6B7280),
                          letterSpacing: 1.2,
                        ),
                      ),
                      LiveTranslatedText(
                        AppLocalizations.of(context).enterProductDetails,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF9CA3AF),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Voice billing live pill button
                KeyedSubtree(
                  key: _voiceCoachKey,
                  child: Material(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () async {
                        _openVoiceBillingAssistant();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(
                              0xFF4F46E5,
                            ).withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LiveVoiceEqualizer(
                              active: _isListening,
                              barCount: 4,
                              maxHeight: 14,
                              minHeight: 4,
                              barWidth: 2.3,
                              spacing: 2,
                              primaryColor: const Color(0xFF4F46E5),
                              secondaryColor: const Color(0xFF0D9488),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.mic_rounded,
                              color: Color(0xFF4F46E5),
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(color: Color(0xFFF3F4F6)),
            const SizedBox(height: 10),

            // Customer phone & Name
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _SalesField(
                    controller: customerPhoneController,
                    label: 'Phone (optional)',
                    icon: Icons.phone_android_rounded,
                    keyboardType: TextInputType.phone,
                    validator: (_) => null,
                    onChanged: _lookupCustomer,
                    suffixIcon: IconButton(
                      icon: const Icon(
                        Icons.person_add_rounded,
                        color: Color(0xFF6366F1),
                        size: 18,
                      ),
                      onPressed: _showQuickAddCustomer,
                      tooltip: 'Quick Add Customer',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: RawAutocomplete<Map<String, dynamic>>(
                    textEditingController: customerNameController,
                    focusNode: FocusNode(),
                    optionsBuilder: (TextEditingValue t) {
                      if (t.text.isEmpty)
                        return const Iterable<Map<String, dynamic>>.empty();
                      final known =
                          context
                              .findAncestorStateOfType<_SalesEntryPageState>()
                              ?._knownCustomers ??
                          [];
                      final q = t.text.toLowerCase();
                      return known.where(
                        (k) => k['name'].toString().toLowerCase().contains(q),
                      );
                    },
                    displayStringForOption: (o) => o['name'].toString(),
                    onSelected: (Map<String, dynamic> selection) {
                      customerNameController.text = selection['name']
                          .toString();
                      _currentCustomerAddress =
                          selection['address']?.toString() ?? '';
                      if (selection['phone'] != null &&
                          selection['phone'].toString().isNotEmpty) {
                        customerPhoneController.text = selection['phone']
                            .toString();
                        _checkPendingDuesAlert(
                          customerPhoneController.text,
                          customerNameController.text,
                        );
                      }
                    },
                    fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                      return _SalesField(
                        controller: ctrl,
                        focusNode: focus,
                        label: 'Customer Name',
                        icon: Icons.person_outline_rounded,
                        keyboardType: TextInputType.name,
                        validator: (_) => null,
                        onChanged: (_) {},
                      );
                    },
                    optionsViewBuilder: (ctx, onSelect, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 8,
                          borderRadius: BorderRadius.circular(AppRadii.input),
                          color: const Color(0xFFF3F4F6),
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 200),
                            width: MediaQuery.of(ctx).size.width - 180,
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xs,
                              ),
                              itemCount: options.length,
                              shrinkWrap: true,
                              itemBuilder: (ctx, idx) {
                                final option = options.elementAt(idx);
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.person_rounded,
                                    color: Color(0xFF6366F1),
                                    size: 18,
                                  ),
                                  title: LiveTranslatedText(
                                    option['name'].toString(),
                                    style: GoogleFonts.poppins(
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: LiveTranslatedText(
                                    'Phone: ${option['phone'] ?? 'N/A'}',
                                    style: GoogleFonts.poppins(
                                      color: Colors.black54,
                                      fontSize: 11,
                                    ),
                                  ),
                                  onTap: () => onSelect(option),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Product entries
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              separatorBuilder: (_, __) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: const Color(0xFFE5E7EB)),
              ),
              itemBuilder: (context, index) {
                final card = _ProductEntryCard(
                  // KEY is critical: without it Flutter reuses widgets in wrong
                  // positions when the list rebuilds, causing typed text to
                  // appear in the wrong field.
                  key: ValueKey('entry_${index}_${entries[index].hashCode}'),
                  index: index,
                  entry: entries[index],
                  showDelete: entries.length > 1,
                  onDelete: () => removeEntry(index),
                  onChanged: _isVoiceProcessing ? () {} : calculateTotal,
                  onScan: _scanProductCode,
                  isHighlighted: _lastAddedRowIndex == index,
                );
                if (index != 0) return card;
                return KeyedSubtree(key: _productCoachKey, child: card);
              },
            ),

            if (_recentHistory.isNotEmpty) ...[
              const SizedBox(height: 20),
              LiveTranslatedText(
                'DETECTION HISTORY (LAST 5)',
                style: GoogleFonts.spaceMono(
                  fontSize: 10,
                  color: Colors.white54,
                  letterSpacing: 1,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ..._recentHistory.map(
                (ev) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        (ev.isFailed ? Colors.red : const Color(0xFF6366F1))
                            .withValues(alpha: 0.12),
                        (ev.isFailed ? Colors.red : const Color(0xFF6366F1))
                            .withValues(alpha: 0.04),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    border: Border.all(
                      color:
                          (ev.isFailed ? Colors.red : const Color(0xFF6366F1))
                              .withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (ev.isFailed ? Colors.red : Colors.black)
                            .withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color:
                              (ev.isFailed
                                      ? Colors.red
                                      : const Color(0xFF6366F1))
                                  .withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          ev.isFailed
                              ? Icons.error_outline
                              : Icons.check_rounded,
                          size: 16,
                          color: ev.isFailed
                              ? Colors.redAccent
                              : const Color(0xFF818CF8),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LiveTranslatedText(
                            '₹${ev.amount.toStringAsFixed(0)}',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                          LiveTranslatedText(
                            ev.decision == PaymentDecision.confirmed
                                ? 'Verified'
                                : 'Likely - Tap to Confirm',
                            style: GoogleFonts.poppins(
                              color: ev.decision == PaymentDecision.confirmed
                                  ? Colors.white54
                                  : Colors.orangeAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          LiveTranslatedText(
                            ev.appDisplayName,
                            style: GoogleFonts.spaceMono(
                              color: Colors.white38,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          LiveTranslatedText(
                            'Just Now',
                            style: GoogleFonts.poppins(
                              color: Colors.white12,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.sm),

            // Add Product button
            SizedBox(
              width: double.infinity,
              height: 38,
              child: OutlinedButton.icon(
                onPressed: addEntry,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 14),
                label: LiveTranslatedText(
                  AppLocalizations.of(context).addProduct,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  foregroundColor: const Color(0xFF6366F1),
                  side: BorderSide(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: const Color(
                    0xFF6366F1,
                  ).withValues(alpha: 0.05),
                ),
              ),
            ),

            const SizedBox(height: AppSpacing.sm),

            // â”€â”€ Payment Status Summary â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            if (totalAmount > 0) _buildPosStatusChip(),
            if (totalAmount > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LiveTranslatedText(
                            'BILLED AMOUNT',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: _posHighContrast ? 11 : 9,
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          LiveTranslatedText(
                            '₹${totalAmount.toStringAsFixed(2)}',
                            style: GoogleFonts.spaceMono(
                              fontSize: _posHighContrast ? 24 : 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LiveTranslatedText(
                            'RECEIVED',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: _posHighContrast ? 11 : 9,
                              color: const Color(0xFF059669),
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          LiveTranslatedText(
                            '₹${_paidAmount.toStringAsFixed(2)}',
                            style: GoogleFonts.spaceMono(
                              fontSize: _posHighContrast ? 22 : 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF059669),
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          LiveTranslatedText(
                            'REMAINING DUE',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: _posHighContrast ? 11 : 9,
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _totalPulse,
                            builder: (context, child) => LiveTranslatedText(
                              '₹${remainingDue.toStringAsFixed(2)}',
                              style: GoogleFonts.spaceMono(
                                fontSize: _posHighContrast ? 22 : 16,
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                                color: Colors.redAccent.withValues(
                                  alpha: _paidAmount > 0 && !_paymentConfirmed
                                      ? 0.5 + (0.5 * _totalPulse.value)
                                      : 1.0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            if (_pendingDetectedPaymentAmount != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFF59E0B),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: AppSpacing.paddingXs,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD97706),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.record_voice_over_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LiveTranslatedText(
                            'SOUNDBOX PAYMENT DETECTED',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF92400E),
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          LiveTranslatedText(
                            '₹${_pendingDetectedPaymentAmount!.toStringAsFixed(2)} is being verified via SMS/UPI channel.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF78350F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            if (SalePaymentPolicy.isPartialPaid(_paidAmount, totalAmount))
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.orange.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orange,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    LiveTranslatedText(
                      'Remaining: Rs.${(totalAmount - _paidAmount).toStringAsFixed(0)}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            if (!SalePaymentPolicy.isFullyPaid(_paidAmount, totalAmount))
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: InkWell(
                  onTap: _pickDueDate,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      border: Border.all(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month,
                          color: Color(0xFF6366F1),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LiveTranslatedText(
                                AppLocalizations.of(context).selectDueDate,
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              LiveTranslatedText(
                                _selectedDueDate == null
                                    ? 'Set Deadline (Optional)'
                                    : DateFormat(
                                        'MMM dd, yyyy',
                                      ).format(_selectedDueDate!),
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.edit, size: 16, color: Colors.grey.shade400),
                      ],
                    ),
                  ),
                ),
              ),

            _buildPaymentSection(),

            if (message.isNotEmpty) ...[
              const SizedBox(height: 14),
              _MessageBanner(message: message),
            ],

            const SizedBox(height: 14),

            // â”€â”€ Clear / New Sale â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            if (entries.isNotEmpty &&
                entries.any((e) => e['item']?.text.isNotEmpty ?? false))
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      for (var entry in entries) {
                        entry['item']?.clear();
                        entry['qty']?.clear();
                        entry['price']?.clear();
                        entry['gst']?.text = '18';
                        entry['barcode']?.clear();
                      }
                      _paidAmount = 0;
                      _cashTendered = 0;
                      _pendingDetectedPaymentAmount = null;
                      _paymentConfirmed = false;
                      _cashierManualOverride = false;
                      message = '';
                      calculateTotal();
                    });
                  },
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: Colors.redAccent,
                  ),
                  label: LiveTranslatedText(
                    'CLEAR / NEW SALE',
                    style: GoogleFonts.poppins(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    backgroundColor: Colors.redAccent.withValues(alpha: 0.05),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPosStatusChip() {
    final lane = PosCheckoutStatus.lane(
      isOnlinePayment: _isOnlinePayment,
      paymentConfirmed: _paymentConfirmed,
      cashierManualOverride: _cashierManualOverride,
      isBorrow: _borrowWaitingForCustomer,
      paidAmount: _paidAmount,
      totalAmount: totalAmount,
    );
    final color = switch (lane) {
      PosPaymentLane.paid ||
      PosPaymentLane.cashReady => const Color(0xFF059669),
      PosPaymentLane.waiting => const Color(0xFF4F46E5),
      PosPaymentLane.partial ||
      PosPaymentLane.cashierOverride => const Color(0xFFB45309),
      PosPaymentLane.credit => const Color(0xFF6B7280),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: LiveTranslatedText(
        PosCheckoutStatus.label(lane),
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontSize: _posHighContrast ? 16 : 13,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _buildPaymentSection() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveTranslatedText(
            AppLocalizations.of(context).paymentMethod,
            style: GoogleFonts.poppins(
              color: const Color(0xFF4B5563),
              fontSize: 12,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),

          // â”€â”€ Premium segmented payment control â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                Expanded(
                  child: _payModeSegment(
                    label: 'Cash',
                    icon: Icons.money_rounded,
                    isOnline: false,
                  ),
                ),
                Expanded(
                  child: _payModeSegment(
                    label: 'UPI / QR',
                    icon: Icons.qr_code_2_rounded,
                    isOnline: true,
                  ),
                ),
              ],
            ),
          ),

          if (_isOnlinePayment) ...[
            const SizedBox(height: 14),

            if (_upiId != null && totalAmount > 0) ...[
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF4F46E5,
                            ).withValues(alpha: 0.25),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                          width: 2,
                        ),
                      ),
                      padding: AppSpacing.paddingSm,
                      child: QrImageView(
                        data:
                            'upi://pay?pa=$_upiId&pn=${Uri.encodeComponent(_shopNameForDynamicQr!)}&am=${totalAmount.toStringAsFixed(2)}&cu=INR&tn=Bill-${DateTime.now().millisecondsSinceEpoch % 10000}',
                        version: QrVersions.auto,
                        size: 200.0,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Colors.black,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    LiveTranslatedText(
                      'Scan to Pay Exactly ₹${totalAmount.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF4F46E5),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Center(
                child: Container(
                  width: double.infinity,
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: AppSpacing.paddingSm,
                        decoration: BoxDecoration(
                          color: AppColors.upiBlue.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: AppColors.upiBlue,
                          size: 42,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      LiveTranslatedText(
                        'Online Payment Not Setup',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF1F2937),
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AnimatedBuilder(
                        animation: _totalPulse,
                        builder: (context, child) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withValues(
                              alpha: 0.06 + (0.06 * _totalPulse.value),
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(
                              color: const Color(0xFF22C55E).withValues(
                                alpha: 0.2 + (0.2 * _totalPulse.value),
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF22C55E,
                                ).withValues(alpha: 0.15 * _totalPulse.value),
                                blurRadius: 16,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Animated pulsing green dot
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.5, end: 1.0),
                                duration: const Duration(milliseconds: 800),
                                curve: Curves.easeInOut,
                                builder: (_, v, __) => Container(
                                  width: 8 + (4 * v),
                                  height: 8 + (4 * v),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF22C55E,
                                    ).withValues(alpha: v),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              LiveTranslatedText(
                                'TRIPLE-CHANNEL DETECTION ACTIVE',
                                style: GoogleFonts.spaceMono(
                                  fontSize: 10,
                                  color: const Color(0xFF166534),
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              Navigator.pushNamed(
                                context,
                                '/shop-profile',
                              ).then((_) {
                                // RELOAD UPI ID after user returns from settings
                                _loadPaymentConfig();
                              }),
                          icon: const Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 18,
                          ),
                          label: const LiveTranslatedText('SET UPI ID NOW'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.upiBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadii.input,
                              ),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            Center(
              child: Column(
                children: [
                  if (kIsWeb && !_paymentConfirmed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: LiveTranslatedText(
                        'Use the Android app to auto-detect UPI.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFFB45309),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (!_paymentConfirmed &&
                      _paymentSoundEnabled &&
                      _hasNotifPermission &&
                      _hasSmsPermission)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: LiveTranslatedText(
                        'Listening',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFF047857),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (!_paymentConfirmed &&
                      (!_hasNotifPermission || !_hasSmsPermission)) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _requestSmsAccessAndRecheck,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFEF4444,
                          ).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(
                              0xFFEF4444,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.notifications_off_rounded,
                              color: Color(0xFFEF4444),
                              size: 16,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            LiveTranslatedText(
                              'Enable SMS & Notification Access to Auto-Detect Payments',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: const Color(0xFFEF4444),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (!kIsWeb && !_paymentConfirmed && _isOnlinePayment)
                    FutureBuilder<bool>(
                      future:
                          PaymentDetectionService.isIgnoringBatteryOptimizations(),
                      builder: (context, snapshot) {
                        final isIgnored = snapshot.data ?? true;
                        if (isIgnored) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: GestureDetector(
                            onTap: () async {
                              await PaymentDetectionService.requestIgnoreBatteryOptimization();
                              setState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFF59E0B),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.battery_alert_rounded,
                                    color: Color(0xFFD97706),
                                    size: 16,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  LiveTranslatedText(
                                    'Disable Battery Saver for 24/7 Soundbox Alerts [Fix]',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: const Color(0xFF92400E),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const LiveTranslatedText(
                            'Cashier override — not UPI verified',
                          ),
                          content: const LiveTranslatedText(
                            'This marks the bill paid by cashier authority only. It is not a detected UPI or SMS payment. Continue?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const LiveTranslatedText('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const LiveTranslatedText(
                                'Record cashier override',
                              ),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      setState(() {
                        _paymentConfirmed = true;
                        _cashierManualOverride = true;
                        _paidAmount = totalAmount;
                        message =
                            'Cashier override recorded (not UPI verified)';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: LiveTranslatedText(
                            'Cashier override recorded. This is not an automatically verified UPI payment.',
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(
                            0xFFF59E0B,
                          ).withValues(alpha: 0.25),
                        ),
                      ),
                      child: LiveTranslatedText(
                        'Cashier override (not UPI verified)',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFFB45309),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (SalePaymentPolicy.isPartialPaid(_paidAmount, totalAmount))
                    GestureDetector(
                      onTap: _showPartialCashDialog,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadii.small),
                          border: Border.all(
                            color: const Color(
                              0xFFF59E0B,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_circle_outline_rounded,
                              color: Color(0xFFF59E0B),
                              size: 14,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            LiveTranslatedText(
                              'Record Partial Cash (Rs.)',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: const Color(0xFFF59E0B),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: LiveTranslatedText(
                '${AppLocalizations.of(context).total}: Rs.${totalAmount.toStringAsFixed(2)}',
                style: GoogleFonts.spaceMono(
                  color: const Color(0xFF22C55E),
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_paymentSoundEnabled && !_paymentConfirmed)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 8,
                      height: 8,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: Color(0xFF22C55E),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    LiveTranslatedText(
                      'Auto-detecting payments...',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF22C55E),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            Center(
              child: LiveTranslatedText(
                AppLocalizations.of(context).askToScan,
                style: GoogleFonts.poppins(
                  color: Colors.grey[400],
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!_paymentConfirmed)
              const SizedBox.shrink()
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF22C55E),
                          size: 18,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        LiveTranslatedText(
                          '${AppLocalizations.of(context).paymentConfirmed} ✍️“',
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF22C55E),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LiveTranslatedText(
                      'Generating bill automatically...',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF22C55E).withValues(alpha: 0.8),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            if (_isOnlinePayment) const SizedBox(height: 10),
            if (_isOnlinePayment)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Colors.amber,
                      size: 16,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: LiveTranslatedText(
                        'No payment QR uploaded. Go to Dashboard → Receive Payment to add your QR.',
                        style: GoogleFonts.poppins(
                          color: Colors.amber,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            _buildCashPaymentSection(),
          ],
        ],
      ),
    );
  }

  Widget _buildCashPaymentSection() {
    final double changeToReturn = math.max(0.0, _cashTendered - totalAmount);
    final List<int> quickNotes = <int>[];
    if (totalAmount > 0) {
      for (final note in [50, 100, 200, 500]) {
        if (note >= totalAmount && !quickNotes.contains(note)) {
          quickNotes.add(note);
        }
      }
      if (quickNotes.isEmpty && totalAmount > 500) {
        final nextHundred = (totalAmount / 100).ceil() * 100;
        final nextFiveHundred = (totalAmount / 500).ceil() * 500;
        if (nextHundred > totalAmount) quickNotes.add(nextHundred);
        if (nextFiveHundred > nextHundred) quickNotes.add(nextFiveHundred);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _paymentConfirmed
                ? const Color(0xFF10B981).withValues(alpha: 0.08)
                : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _paymentConfirmed
                  ? const Color(0xFF10B981).withValues(alpha: 0.4)
                  : const Color(0xFFE5E7EB),
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveTranslatedText(
                        'CASH TENDERED',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF6B7280),
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LiveTranslatedText(
                        '₹${(_cashTendered > 0 ? _cashTendered : _paidAmount).toStringAsFixed(0)}',
                        style: GoogleFonts.spaceMono(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF111827),
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (changeToReturn > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          LiveTranslatedText(
                            'CHANGE TO RETURN',
                            style: GoogleFonts.poppins(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF15803D),
                            ),
                          ),
                          LiveTranslatedText(
                            '₹${changeToReturn.toStringAsFixed(0)}',
                            style: GoogleFonts.spaceMono(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF15803D),
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (_paymentConfirmed) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF10B981),
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    LiveTranslatedText(
                      'Cash Payment Confirmed',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF047857),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _paidAmount = 0.0;
                          _cashTendered = 0.0;
                          _paymentConfirmed = false;
                        });
                        HapticFeedback.selectionClick();
                      },
                      child: LiveTranslatedText(
                        'Reset',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (totalAmount > 0) ...[
          const SizedBox(height: 12),
          LiveTranslatedText(
            'QUICK CASH CHIPS',
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF9CA3AF),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(
                    Icons.flash_on_rounded,
                    size: 14,
                    color: Color(0xFF059669),
                  ),
                  label: LiveTranslatedText(
                    'Exact ₹${totalAmount.toStringAsFixed(0)}',
                  ),
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF059669),
                  ),
                  backgroundColor: const Color(0xFFECFDF5),
                  side: const BorderSide(color: Color(0xFFA7F3D0)),
                  onPressed: () {
                    setState(() {
                      _paidAmount = totalAmount;
                      _cashTendered = totalAmount;
                      _paymentConfirmed = true;
                    });
                    HapticFeedback.mediumImpact();
                  },
                ),
                for (final note in quickNotes) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ActionChip(
                    label: LiveTranslatedText('₹$note'),
                    labelStyle: GoogleFonts.spaceMono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E293B),
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    onPressed: () {
                      setState(() {
                        _cashTendered = note.toDouble();
                        _paidAmount = totalAmount;
                        _paymentConfirmed = true;
                      });
                      HapticFeedback.mediumImpact();
                    },
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  avatar: const Icon(
                    Icons.edit_note_rounded,
                    size: 14,
                    color: Color(0xFF4B5563),
                  ),
                  label: const LiveTranslatedText('Custom'),
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF4B5563),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  onPressed: _showPartialCashDialog,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _payModeBtn(String label, IconData icon, bool isOnline) {
    final selected = _isOnlinePayment == isOnline;
    final color = isOnline ? const Color(0xFF22C55E) : const Color(0xFFF59E0B);
    return GestureDetector(
      onTap: () => setState(() {
        _isOnlinePayment = isOnline;
        _paymentConfirmed = false;
        _cashierManualOverride = false;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.12),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? color : Colors.grey, size: 20),
            const SizedBox(height: 4),
            LiveTranslatedText(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                color: selected ? color : Colors.grey,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // â”€â”€ Premium segmented payment button â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Widget _payModeSegment({
    required String label,
    required IconData icon,
    required bool isOnline,
  }) {
    final bool selected = _isOnlinePayment == isOnline;
    final Color activeColor = isOnline
        ? AppColors.upiBlue
        : AppColors.brandEmerald;
    return GestureDetector(
      onTap: () => setState(() {
        _isOnlinePayment = isOnline;
        _paymentConfirmed = false;
        _cashierManualOverride = false;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? activeColor : const Color(0xFF9CA3AF),
            ),
            const SizedBox(width: 6),
            LiveTranslatedText(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? activeColor : const Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductEntryCard extends StatefulWidget {
  final int index;
  final Map<String, TextEditingController> entry;
  final bool showDelete;
  final VoidCallback onDelete;
  final VoidCallback onChanged;
  final VoidCallback onScan;
  final bool isHighlighted;

  const _ProductEntryCard({
    super.key,
    required this.index,
    required this.entry,
    required this.showDelete,
    required this.onDelete,
    required this.onChanged,
    required this.onScan,
    this.isHighlighted = false,
  });

  @override
  State<_ProductEntryCard> createState() => _ProductEntryCardState();
}

class _ProductEntryCardState extends State<_ProductEntryCard> {
  late final FocusNode _itemFocusNode;

  @override
  void initState() {
    super.initState();
    _itemFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _itemFocusNode.dispose();
    super.dispose();
  }

  Map<String, TextEditingController> get entry => widget.entry;
  int get index => widget.index;
  bool get showDelete => widget.showDelete;
  VoidCallback get onDelete => widget.onDelete;
  VoidCallback get onChanged => widget.onChanged;
  VoidCallback get onScan => widget.onScan;
  bool get isHighlighted => widget.isHighlighted;

  @override
  Widget build(BuildContext context) {
    // All items (manual and voice-detected) now use the inline form
    return _InlineEntryForm(
      index: index,
      entry: entry,
      showDelete: showDelete,
      onDelete: onDelete,
      onChanged: onChanged,
      onScan: onScan,
      isHighlighted: isHighlighted,
    );
  }
}

/// Classic inline entry form used for manually added items.
/// Voice-detected items use the compact [_ProductEntryCard] review row instead.
class _InlineEntryForm extends StatefulWidget {
  final int index;
  final Map<String, TextEditingController> entry;
  final bool showDelete;
  final VoidCallback onDelete;
  final VoidCallback onChanged;
  final VoidCallback onScan;
  final bool isHighlighted;

  const _InlineEntryForm({
    required this.index,
    required this.entry,
    required this.showDelete,
    required this.onDelete,
    required this.onChanged,
    required this.onScan,
    this.isHighlighted = false,
  });

  @override
  State<_InlineEntryForm> createState() => _InlineEntryFormState();
}

class _InlineEntryFormState extends State<_InlineEntryForm> {
  late final FocusNode _itemFocusNode;

  Map<String, TextEditingController> get entry => widget.entry;
  int get index => widget.index;
  bool get showDelete => widget.showDelete;
  VoidCallback get onDelete => widget.onDelete;
  VoidCallback get onChanged => widget.onChanged;
  VoidCallback get onScan => widget.onScan;
  bool get isHighlighted => widget.isHighlighted;

  @override
  void initState() {
    super.initState();
    _itemFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _itemFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double price = double.tryParse(entry['price']!.text) ?? 0;
    final double discount =
        double.tryParse(entry['discount']?.text ?? '0') ?? 0;
    final double gst = double.tryParse(entry['gst']?.text ?? '0') ?? 0;
    final double qty = double.tryParse(entry['qty']!.text) ?? 0;

    final double subtotal = qty * (price - discount);
    final double gstAmount = subtotal * (gst / 100);
    final double itemTotal = subtotal + gstAmount;

    Widget quantityField() => _SalesField(
      controller: entry['qty']!,
      label: 'Quantity',
      icon: Icons.add_box_rounded,
      keyboardType: TextInputType.number,
      accentColor: const Color(0xFF059669),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Enter quantity';
        try {
          final quantity = double.parse(v.trim());
          if (quantity <= 0) return 'Quantity must be above 0';
          if (quantity > 1000000) return 'Too large';
          return null;
        } catch (_) {
          return 'Invalid';
        }
      },
      onChanged: (_) => onChanged(),
    );

    Widget unitPriceField() => _SalesField(
      controller: entry['price']!,
      label: 'Unit price (₹)',
      icon: Icons.currency_rupee_rounded,
      keyboardType: TextInputType.number,
      accentColor: const Color(0xFFF59E0B),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Enter price';
        try {
          final unitPrice = double.parse(v.trim());
          if (unitPrice <= 0) return 'Price must be above 0';
          if (unitPrice > 10000000) return 'Too large';
          return null;
        } catch (_) {
          return 'Invalid';
        }
      },
      onChanged: (_) => onChanged(),
    );

    Widget discountField() => _SalesField(
      controller: entry['discount']!,
      label: 'Discount (₹)',
      icon: Icons.currency_rupee_rounded,
      keyboardType: TextInputType.number,
      accentColor: Colors.deepOrange,
      onChanged: (_) => onChanged(),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted
            ? const Color(0xFF10B981).withValues(alpha: 0.06)
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isHighlighted
              ? const Color(0xFF10B981)
              : const Color(0xFFE5E7EB),
          width: isHighlighted ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Number badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.2),
                  ),
                ),
                child: LiveTranslatedText(
                  '#${index + 1}',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    color: const Color(0xFF4F46E5),
                  ),
                ),
              ),
              if (showDelete)
                GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.redAccent,
                      size: 14,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          RawAutocomplete<Map<String, dynamic>>(
            textEditingController: entry['item']!,
            focusNode: _itemFocusNode,
            optionsBuilder: (TextEditingValue t) {
              if (t.text.isEmpty)
                return const Iterable<Map<String, dynamic>>.empty();
              final known =
                  context
                      .findAncestorStateOfType<_SalesEntryPageState>()
                      ?._knownProducts ??
                  [];
              final parentState = context
                  .findAncestorStateOfType<_SalesEntryPageState>();
              final q = t.text.toLowerCase().trim();

              // Fuzzy match with similarity threshold and sorting
              final matches = <Map<String, dynamic>>[];
              for (var product in known) {
                final prodName = product['name']
                    .toString()
                    .toLowerCase()
                    .trim();

                // Exact substring match (highest priority)
                if (prodName.contains(q)) {
                  matches.add(product);
                } else if (parentState != null && q.length > 1) {
                  // Fuzzy similarity match with 30% threshold
                  final similarity = parentState._calculateBigramSimilarity(
                    q,
                    prodName,
                  );
                  if (similarity >= 0.3) {
                    matches.add(product);
                  }
                }
              }

              // Sort: exact matches first, then by substring position, then by other fuzzy matches
              matches.sort((a, b) {
                final aName = a['name'].toString().toLowerCase().trim();
                final bName = b['name'].toString().toLowerCase().trim();
                final aExact = aName.contains(q);
                final bExact = bName.contains(q);

                if (aExact && !bExact) return -1;
                if (!aExact && bExact) return 1;

                if (aExact && bExact) {
                  // Both exact: sort by position of match
                  return (aName.indexOf(q)).compareTo(bName.indexOf(q));
                }

                // Fuzzy matches: sort by similarity
                if (parentState != null) {
                  final aSim = parentState._calculateBigramSimilarity(q, aName);
                  final bSim = parentState._calculateBigramSimilarity(q, bName);
                  return bSim.compareTo(aSim); // Higher similarity first
                }
                return 0;
              });

              return matches;
            },
            displayStringForOption: (o) => o['name'].toString(),
            onSelected: (Map<String, dynamic> selection) {
              entry['item']!.text = selection['name'].toString();
              if (selection['price'] != null &&
                  selection['price'].toString() != '0') {
                entry['price']?.text = selection['price'].toString();
              }
              if (selection['gst'] != null) {
                entry['gst']?.text = selection['gst'].toString();
              }
              if (selection['barcode'] != null &&
                  selection['barcode'].toString().isNotEmpty) {
                entry['barcode']?.text = selection['barcode'].toString();
              }
              final isCatalogRecord = selection['source'] != 'Sales History';
              final selectedId = isCatalogRecord
                  ? (selection['id'] ?? selection['product_id'] ?? '')
                        .toString()
                        .trim()
                  : '';
              entry['product_id'] ??= TextEditingController();
              entry['product_id']!.text = selectedId;
              entry['catalog_price'] ??= TextEditingController();
              entry['catalog_price']!.text = isCatalogRecord
                  ? (selection['price'] ?? '').toString()
                  : '';
              onChanged();
            },
            fieldViewBuilder: (ctx, ctrl, focus, onSub) {
              final state = context
                  .findAncestorStateOfType<_SalesEntryPageState>();
              return _SalesField(
                controller: ctrl,
                focusNode: focus,
                label: 'Product Name',
                icon: Icons.inventory_2_outlined,
                showGuidedDictation: false,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.language_rounded,
                        size: 18,
                        color: Color(0xFF6366F1),
                      ),
                      onPressed: () {
                        if (state != null) {
                          state._showLanguageMenu(context);
                        }
                      },
                      tooltip: 'Select Language & Keyboard',
                    ),
                    IconButton(
                      icon: Icon(
                        state?._isListening == true
                            ? Icons.graphic_eq_rounded
                            : Icons.mic_none_rounded,
                        size: 18,
                        color: const Color(0xFF6366F1),
                      ),
                      onPressed: () {
                        if (state != null) {
                          state._startListeningForItem(ctrl);
                        }
                      },
                      tooltip: 'Speak Product Name Alone',
                    ),
                  ],
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter product name'
                    : null,
                onChanged: (_) => onChanged(),
              );
            },
            optionsViewBuilder: (ctx, onSelect, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 12,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  color: Colors.white,
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 280),
                    width: MediaQuery.of(ctx).size.width - 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      itemCount: options.length,
                      shrinkWrap: true,
                      itemBuilder: (ctx, idx) {
                        final option = options.elementAt(idx);
                        final stock = option['stock'] ?? 0;
                        final isLowStock = stock > 0 && stock <= 10;
                        final isOutOfStock = stock == 0;
                        final stockColor = isOutOfStock
                            ? Colors.red
                            : isLowStock
                            ? Colors.orange
                            : Colors.green;

                        return Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(AppRadii.input),
                            border: Border.all(
                              color: const Color(0xFFE5E7EB),
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF6366F1,
                                ).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.inventory_2_rounded,
                                color: const Color(0xFF6366F1),
                                size: 22,
                              ),
                            ),
                            title: LiveTranslatedText(
                              option['name'].toString(),
                              style: GoogleFonts.poppins(
                                color: Colors.black87,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: stockColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isOutOfStock
                                            ? Icons.block
                                            : isLowStock
                                            ? Icons.warning_amber
                                            : Icons.check_circle,
                                        size: 10,
                                        color: stockColor,
                                      ),
                                      const SizedBox(width: 3),
                                      LiveTranslatedText(
                                        isOutOfStock ? 'OUT' : '$stock',
                                        style: GoogleFonts.poppins(
                                          color: stockColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                LiveTranslatedText(
                                  '₹${option['price']}',
                                  style: GoogleFonts.poppins(
                                    color: const Color(0xFF059669),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                LiveTranslatedText(
                                  'GST: ${option['gst']}%',
                                  style: GoogleFonts.poppins(
                                    color: Colors.black45,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                            trailing: const Icon(
                              Icons.add_circle_outline_rounded,
                              color: Color(0xFF6366F1),
                              size: 20,
                            ),
                            onTap: () => onSelect(option),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          _SalesField(
            controller: entry['barcode'] ?? TextEditingController(),
            label: 'Barcode (Optional)',
            hint: 'Scan or enter barcode (optional)',
            icon: Icons.qr_code_2_rounded,
            accentColor: const Color(0xFF8B5CF6),
            suffixIcon: IconButton(
              icon: const Icon(Icons.barcode_reader, size: 18),
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.8),
              onPressed: onScan,
              tooltip: 'Scan barcode',
            ),
            textInputAction: TextInputAction.next,
            onSubmitted: (val) {
              if (val.trim().isNotEmpty) {
                onScan();
              }
            },
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: AppSpacing.xs),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 560) {
                return Column(
                  children: [
                    quantityField(),
                    const SizedBox(height: AppSpacing.xs),
                    unitPriceField(),
                    const SizedBox(height: AppSpacing.xs),
                    discountField(),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 2, child: quantityField()),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(flex: 3, child: unitPriceField()),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(flex: 2, child: discountField()),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const LiveTranslatedText(
                            'Subtotal',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '₹${subtotal.toStringAsFixed(2)}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: const Color(0xFF6B7280),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      if (gst > 0)
                        Row(
                          children: [
                            const LiveTranslatedText(
                              'GST',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${gst.toStringAsFixed(0)}%  ₹${gstAmount.toStringAsFixed(2)}',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF4F46E5),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const LiveTranslatedText(
                      'Line total',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    LiveTranslatedText(
                      '₹${itemTotal.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemEditModal extends StatefulWidget {
  final Map<String, TextEditingController> entry;
  final int index;
  final VoidCallback onSave;
  final VoidCallback? onDelete;
  final VoidCallback onScan;
  final _SalesEntryPageState? parentState;

  const _ItemEditModal({
    required this.entry,
    required this.index,
    required this.onSave,
    required this.onDelete,
    required this.onScan,
    required this.parentState,
  });

  @override
  State<_ItemEditModal> createState() => _ItemEditModalState();
}

class _ItemEditModalState extends State<_ItemEditModal> {
  late TextEditingController _nameCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _unitCtrl;
  late TextEditingController _rateCtrl;
  late TextEditingController _discPctCtrl;
  late TextEditingController _discAmtCtrl;
  late TextEditingController _gstCtrl;
  late FocusNode _nameFocus;
  late FocusNode _qtyFocus;
  late FocusNode _rateFocus;

  String _selectedTax = 'None';
  final List<String> _taxOptions = ['None', '5%', '12%', '18%', '28%'];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.entry['item']!.text);
    _qtyCtrl = TextEditingController(text: widget.entry['qty']!.text);
    _unitCtrl = TextEditingController(text: 'kg'); // Default unit
    _rateCtrl = TextEditingController(text: widget.entry['price']!.text);
    _discPctCtrl = TextEditingController(text: '0');
    _discAmtCtrl = TextEditingController(
      text: widget.entry['discount']?.text ?? '0',
    );
    _gstCtrl = TextEditingController(text: widget.entry['gst']?.text ?? '0');
    _nameFocus = FocusNode();
    _qtyFocus = FocusNode();
    _rateFocus = FocusNode();

    // Set initial tax selection
    final gst = double.tryParse(_gstCtrl.text) ?? 0.0;
    if (gst > 0) {
      _selectedTax = '${gst.toInt()}%';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _rateCtrl.dispose();
    _discPctCtrl.dispose();
    _discAmtCtrl.dispose();
    _gstCtrl.dispose();
    _nameFocus.dispose();
    _qtyFocus.dispose();
    _rateFocus.dispose();
    super.dispose();
  }

  double get _quantity => double.tryParse(_qtyCtrl.text) ?? 0.0;
  double get _rate => double.tryParse(_rateCtrl.text) ?? 0.0;
  double get _subtotal => _quantity * _rate;
  double get _discountPct => double.tryParse(_discPctCtrl.text) ?? 0.0;
  double get _discountAmt => double.tryParse(_discAmtCtrl.text) ?? 0.0;
  double get _effectiveDiscount =>
      _discountAmt > 0 ? _discountAmt : (_subtotal * _discountPct / 100);
  double get _taxableAmount =>
      (_subtotal - _effectiveDiscount).clamp(0.0, double.infinity);
  double get _taxRate => _selectedTax == 'None'
      ? 0.0
      : double.tryParse(_selectedTax.replaceAll('%', '')) ?? 0.0;
  double get _taxAmount => _taxableAmount * _taxRate / 100;
  double get _total => _taxableAmount + _taxAmount;

  void _save() {
    widget.entry['item']!.text = _nameCtrl.text;
    widget.entry['qty']!.text = _qtyCtrl.text;
    widget.entry['price']!.text = _rateCtrl.text;
    widget.entry['discount']?.text = _effectiveDiscount.toString();
    widget.entry['gst']?.text = _taxRate.toString();
    widget.onSave();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.button),
      ),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Edit Item',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.close, color: Color(0xFF64748B)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Item Name / Code
            Text(
              'ITEM NAME / ITEM CODE',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    focusNode: _nameFocus,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: const Color(0xFF1E293B),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter item name',
                      hintStyle: GoogleFonts.poppins(
                        color: const Color(0xFF9CA3AF),
                        fontSize: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadii.small),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadii.small),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadii.small),
                        borderSide: const BorderSide(color: Color(0xFF4F46E5)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(
                    'Add new item',
                    style: GoogleFonts.poppins(fontSize: 11),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF4F46E5),
                    side: const BorderSide(color: Color(0xFF4F46E5)),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: widget.onScan,
              icon: const Icon(Icons.qr_code_scanner, size: 14),
              label: Text(
                '+ Scan Barcode',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // Quantity and Unit
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'QUANTITY',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _qtyCtrl,
                        focusNode: _qtyFocus,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: const Color(0xFF1E293B),
                        ),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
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
                        'UNIT',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _unitCtrl,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: const Color(0xFF1E293B),
                        ),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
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
            const SizedBox(height: AppSpacing.sm),

            // Rate and Tax
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RATE (PRICE/UNIT)',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _rateCtrl,
                        focusNode: _rateFocus,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: const Color(0xFF1E293B),
                        ),
                        decoration: InputDecoration(
                          prefixText: '₹',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadii.small),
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
                        'TAX',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                          borderRadius: BorderRadius.circular(AppRadii.small),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedTax,
                            isExpanded: true,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: const Color(0xFF1E293B),
                            ),
                            items: _taxOptions
                                .map(
                                  (tax) => DropdownMenuItem(
                                    value: tax,
                                    child: Text(tax),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedTax = value);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Totals Section
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(AppRadii.small),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOTALS & TAXES',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _totalRow(
                    'Subtotal (Rate x Qty)',
                    '₹${_subtotal.toStringAsFixed(2)}',
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Discount',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      SizedBox(
                        width: 60,
                        child: TextField(
                          controller: _discPctCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(fontSize: 12),
                          decoration: InputDecoration(
                            suffixText: '%',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      SizedBox(
                        width: 70,
                        child: TextField(
                          controller: _discAmtCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(fontSize: 12),
                          decoration: InputDecoration(
                            prefixText: '₹',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _totalRow('Tax %', '$_selectedTax'),
                  _totalRow('Tax Amount', '₹${_taxAmount.toStringAsFixed(2)}'),
                  const SizedBox(height: AppSpacing.xs),
                  Container(height: 1, color: const Color(0xFFE5E7EB)),
                  const SizedBox(height: AppSpacing.xs),
                  _totalRow(
                    'Total Amount',
                    '₹${_total.toStringAsFixed(2)}',
                    isBold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.small),
                      ),
                    ),
                    child: Text(
                      'Save',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (widget.onDelete != null) ...[
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () {
                      widget.onDelete!();
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      'Remove line',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: const Color(0xFFEF4444),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: const Color(0xFF64748B),
            fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: const Color(0xFF1E293B),
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SalesField extends StatefulWidget {
  const _SalesField({
    required this.controller,
    required this.label,
    required this.icon,
    this.validator,
    this.onChanged,
    this.keyboardType,
    this.accentColor = const Color(0xFF6366F1),
    this.suffixIcon,
    this.hint,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
    this.showGuidedDictation = true,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final Color accentColor;
  final Widget? suffixIcon;
  final String? hint;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool showGuidedDictation;

  @override
  State<_SalesField> createState() => _SalesFieldState();
}

class _SalesFieldState extends State<_SalesField> {
  bool _focused = false;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() => _focused = _focusNode.hasFocus);
      if (_focusNode.hasFocus) {
        FocusScope.of(context).requestFocus(_focusNode);
      }
    }
  }

  @override
  void didUpdateWidget(_SalesField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      _focusNode.removeListener(_onFocusChange);
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trailingIcon = widget.suffixIcon;
    return TextFormField(
      controller: widget.controller,
      focusNode: _focusNode,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction ?? TextInputAction.next,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      onTap: () {
        FocusScope.of(context).requestFocus(_focusNode);
      },
      style: GoogleFonts.poppins(
        fontSize: 16,
        color: Colors.black,
        fontWeight: FontWeight.bold,
      ),
      decoration: InputDecoration(
        label: LiveTranslatedText(
          widget.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        hintText: widget.hint,
        labelStyle: GoogleFonts.poppins(
          fontSize: 14,
          color: _focused ? widget.accentColor : const Color(0xFF6B7280),
        ),
        prefixIcon: Icon(
          widget.icon,
          size: 20,
          color: _focused ? widget.accentColor : const Color(0xFF9CA3AF),
        ),
        isDense: true,
        filled: true,
        fillColor: _focused
            ? widget.accentColor.withValues(alpha: 0.08)
            : const Color(0xFFF9FAFB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: widget.accentColor, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2.0),
        ),
        errorStyle: GoogleFonts.poppins(
          fontSize: 11,
          color: const Color(0xFFEF4444),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        suffixIcon: widget.showGuidedDictation
            ? GuidedFieldControls(
                step: 'inputField',
                controller: widget.controller,
                languageCode: context
                    .read<LanguageProvider>()
                    .locale
                    .languageCode,
                trailing: trailingIcon,
              )
            : trailingIcon,
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});
  final String message;

  bool get _isSuccess =>
      message.contains('✅') ||
      message.contains('success') ||
      message.contains('✍️“');

  @override
  Widget build(BuildContext context) {
    final color = _isSuccess
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            _isSuccess
                ? Icons.check_circle_rounded
                : Icons.error_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LiveTranslatedText(
              message,
              style: GoogleFonts.poppins(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.isLoading,
    required this.onTap,
    this.height = 40,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool isLoading;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: height,
        decoration: BoxDecoration(
          color: onTap == null ? color.withValues(alpha: 0.25) : color,
          borderRadius: BorderRadius.circular(10),
          boxShadow: onTap == null
              ? []
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Center(
          child: isLoading
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    LiveTranslatedText(
                      label,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: .3,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DialogBtn extends StatelessWidget {
  const _DialogBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.textColor,
    this.borderColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color textColor;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: borderColor != null
                ? Border.all(color: borderColor!)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: textColor),
              const SizedBox(width: 5),
              LiveTranslatedText(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QrDialog extends StatelessWidget {
  const _QrDialog({
    required this.qrImageUrl,
    required this.billContent,
    required this.billText,
    required this.mounted,
    required this.context,
  });

  final String qrImageUrl;
  final StringBuffer billContent;
  final String billText;
  final bool mounted;
  final BuildContext context;

  @override
  Widget build(BuildContext ctx) {
    return AlertDialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: LiveTranslatedText(
        'Bill QR Code',
        style: GoogleFonts.playfairDisplay(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              child: Image.network(
                qrImageUrl,
                width: 240,
                height: 240,
                cacheWidth: 480,
                cacheHeight: 480,
                errorBuilder: (c, e, s) => LiveTranslatedText(
                  'Unable to load QR image',
                  style: GoogleFonts.poppins(color: Colors.red, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0F1A),
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LiveTranslatedText(
                    'Bill content (scan or copy):',
                    style: GoogleFonts.poppins(
                      color: Colors.white60,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    billContent.toString(),
                    style: GoogleFonts.spaceMono(
                      fontSize: 10.5,
                      color: Colors.white54,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _TextBtn(
                        label: 'Copy',
                        icon: Icons.copy_rounded,
                        onTap: () {
                          Clipboard.setData(
                            ClipboardData(text: billContent.toString()),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: LiveTranslatedText(
                                'Bill copied to clipboard',
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _TextBtn(
                        label: 'Share',
                        icon: Icons.share_rounded,
                        onTap: () =>
                            Share.share(billText, subject: 'Sales Bill'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            LiveTranslatedText(
              'Scan this QR to load bill on any device',
              style: GoogleFonts.poppins(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: LiveTranslatedText(
            'Close',
            style: GoogleFonts.poppins(
              color: const Color(0xFF6366F1),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _TextBtn extends StatelessWidget {
  const _TextBtn({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF6366F1).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.small),
          border: Border.all(
            color: const Color(0xFF6366F1).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: const Color(0xFF818CF8)),
            const SizedBox(width: 4),
            LiveTranslatedText(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: const Color(0xFF818CF8),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
//  AppBar icon button
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _AppBarIconBtn extends StatelessWidget {
  const _AppBarIconBtn({required this.icon, required this.onTap, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: SizedBox(
            width: 48,
            height: 56,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildSetupStep(String number, String text) {
  return Row(
    children: [
      Container(
        width: 20,
        height: 20,
        decoration: const BoxDecoration(
          color: Color(0xFF4F46E5),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: LiveTranslatedText(
            number,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: LiveTranslatedText(
          text,
          style: GoogleFonts.poppins(
            color: const Color(0xFF1F2937),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
//  Helpers
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: size * 0.85,
              spreadRadius: size * 0.06,
            ),
          ],
        ),
      ),
    );
  }
}

class _GridLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.022)
      ..strokeWidth = .7;
    for (double x = -size.height; x < size.width + size.height; x += 38) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => false;
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
//  Premium Bill Image Dialog  (share as PNG, button outside dialog)
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _BillImageDialog extends StatefulWidget {
  const _BillImageDialog({
    required this.billKey,
    required this.onPrint,
    required this.snapshot,
    required this.totalAmount,
    required this.billNumber,
    required this.dateStr,
    required this.timeStr,
    required this.paymentMode,
    required this.shopName,
    required this.shopPhone,
    required this.shopLocation,
    required this.shopType,
    required this.shopEmail,
    required this.customerPhone,
    this.shopLogo,
    this.withGstInitial = true,
  });

  final GlobalKey billKey;
  final Future<void> Function(double gstPercent) onPrint;
  final List<Map<String, dynamic>> snapshot;
  final double totalAmount;
  final String billNumber;
  final String dateStr;
  final String timeStr;
  final String paymentMode;
  final String shopName;
  final String shopPhone;
  final String shopLocation;
  final String shopType;
  final String shopEmail;
  final String customerPhone;
  final String? shopLogo;
  final bool withGstInitial;

  @override
  State<_BillImageDialog> createState() => _BillImageDialogState();
}

class _BillImageDialogState extends State<_BillImageDialog> {
  bool _sharing = false;
  bool _printing = false;
  late bool _withGst;

  @override
  void initState() {
    super.initState();
    _withGst = widget.withGstInitial;
  }

  double get _visibleBillTotal {
    var subtotal = 0.0;
    var tax = 0.0;
    for (final item in widget.snapshot) {
      final qtyRaw = item['qty'] ?? 0;
      final priceRaw = item['price'] ?? 0;
      final rateRaw =
          item['gstPercent'] ?? item['gst_percent'] ?? item['gst'] ?? 0;
      final qty = qtyRaw is num
          ? qtyRaw.toDouble()
          : double.tryParse(qtyRaw.toString()) ?? 0.0;
      final price = priceRaw is num
          ? priceRaw.toDouble()
          : double.tryParse(priceRaw.toString()) ?? 0.0;
      final rate = rateRaw is num
          ? rateRaw.toDouble()
          : double.tryParse(rateRaw.toString()) ?? 0.0;
      subtotal += qty * price;
      if (_withGst && rate > 0) tax += qty * price * rate / 100;
    }
    return double.parse((subtotal + tax).toStringAsFixed(2));
  }

  Future<Uint8List> _captureBillPng() async {
    await Future.delayed(const Duration(milliseconds: 80));
    final boundary =
        widget.billKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) throw Exception('Cannot find bill widget');
    // Capture at a reasonable pixel ratio (3.0) to avoid lagging on mobile/web.
    final img = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) throw Exception('Cannot encode image');
    return byteData.buffer.asUint8List();
  }

  Future<void> _shareAsImage() async {
    setState(() => _sharing = true);
    try {
      final bytes = await _captureBillPng();
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'bill_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await Share.shareXFiles([xFile], subject: 'Sales Bill');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText('Share failed: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
    if (mounted) setState(() => _sharing = false);
  }

  Future<void> _promptWhatsAppShare() async {
    final controller = TextEditingController();
    controller.text = widget.customerPhone;
    final phone = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const LiveTranslatedText('Send bill via WhatsApp'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            label: LiveTranslatedText('Customer WhatsApp number'),
            hint: LiveTranslatedText('e.g. 919876543210 (with country code)'),
            helper: LiveTranslatedText(
              'You can send to non-contacts using wa.me link',
            ),
            suffixIcon: GuidedFieldControls(
              step: 'inputField',
              controller: controller,
              languageCode: context
                  .read<LanguageProvider>()
                  .locale
                  .languageCode,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const LiveTranslatedText('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const LiveTranslatedText('Send'),
          ),
        ],
      ),
    );
    if (phone == null) return;
    if (phone.isEmpty) {
      // If no number provided, just share the bill image using system share UI
      await _shareAsImage();
      return;
    }
    await _shareBillToWhatsApp(phone);
  }

  Future<void> _shareBillToWhatsApp(String phone) async {
    setState(() => _sharing = true);
    try {
      final bytes = await _captureBillPng();
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'bill_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final message =
          'Thank you for shopping at ${widget.shopName}\nYour bill total is ₹${_visibleBillTotal.toStringAsFixed(2)}.\nBill No: ${widget.billNumber}.';

      // Sharing via wa.me allows sending to non-contacts easily
      // Ensure phone is cleaned and has country code
      String cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.length == 10)
        cleanPhone = '91$cleanPhone'; // Default to India if 10 digits

      final url =
          'https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}';
      if (await canLaunchUrlString(url)) {
        await launchUrlString(url, mode: LaunchMode.externalApplication);
      }

      // We still share the file. WhatsApp usually prioritizes the "Send to" contact if opened from link
      await Share.shareXFiles([xFile], text: message, subject: 'Sales Bill');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText('WhatsApp share failed: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top bar with close + share ──────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      padding: AppSpacing.paddingXs,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  LiveTranslatedText(
                    'Bill Preview',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. GST Toggle Button
                      GestureDetector(
                        onTap: () => setState(() => _withGst = !_withGst),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: _withGst
                                ? AppColors.brand.withValues(alpha: 0.18)
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _withGst
                                  ? AppColors.brand
                                  : Colors.white24,
                            ),
                          ),
                          child: Icon(
                            _withGst
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: _withGst
                                ? AppColors.brandSubtle
                                : Colors.white38,
                            size: 18,
                          ),
                        ),
                      ),
                      // 2. BT PRINT BUTTON: invoke the owning page explicitly;
                      // a dialog route is not a descendant of the page State.
                      GestureDetector(
                        onTap: _printing
                            ? null
                            : () async {
                                setState(() => _printing = true);
                                try {
                                  await widget.onPrint(_withGst ? 18.0 : 0.0);
                                } catch (error) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: LiveTranslatedText(
                                          'Print failed: ' + error.toString(),
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted)
                                    setState(() => _printing = false);
                                }
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.blueAccent.withValues(alpha: 0.5),
                            ),
                          ),
                          child: _printing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.print_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                      // 3. WHATSAPP BUTTON
                      GestureDetector(
                        onTap: _sharing ? null : _promptWhatsAppShare,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: AppColors.listening.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.listening.withValues(alpha: 0.7),
                            ),
                          ),
                          child: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      // 4. SHARE BUTTON (Combined)
                      GestureDetector(
                        onTap: _sharing ? null : _shareAsImage,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.brand, Color(0xFF8B5CF6)],
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.input),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.brand.withValues(alpha: 0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: _sharing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.share_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── Bill card (captured as image) ──────────────────────────
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: RepaintBoundary(
                  key: widget.billKey,
                  child: Center(
                    child: ConstrainedBox(
                      // Larger capture so shared image looks bigger,
                      // with bigger receipt dimensions for better visibility.
                      constraints: const BoxConstraints(
                        maxWidth: 380,
                        minHeight: 750,
                      ),
                      child: _BillCard(
                        snapshot: widget.snapshot,
                        totalAmount: widget.totalAmount,
                        billNumber: widget.billNumber,
                        dateStr: widget.dateStr,
                        timeStr: widget.timeStr,
                        paymentMode: widget.paymentMode,
                        shopName: widget.shopName,
                        shopPhone: widget.shopPhone,
                        shopLocation: widget.shopLocation,
                        shopType: widget.shopType,
                        shopEmail: widget.shopEmail,
                        shopLogo: widget.shopLogo,
                        withGst: _withGst,
                      ),
                    ),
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

// ─────────────────────────────────────────────────────────────────────────────
//  The actual bill card widget (what gets captured as image)
// ─────────────────────────────────────────────────────────────────────────────

class _BillCard extends StatelessWidget {
  const _BillCard({
    required this.snapshot,
    required this.totalAmount,
    required this.billNumber,
    required this.dateStr,
    required this.timeStr,
    required this.paymentMode,
    required this.shopName,
    required this.shopPhone,
    required this.shopLocation,
    required this.shopType,
    required this.shopEmail,
    this.shopLogo,
    this.withGst = true,
  });

  final List<Map<String, dynamic>> snapshot;
  final double totalAmount;
  final String billNumber;
  final String dateStr;
  final String timeStr;
  final String paymentMode;
  final String shopName;
  final String shopPhone;
  final String shopLocation;
  final String shopType;
  final String shopEmail;
  final String? shopLogo;
  final bool withGst;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final normalizedPayment = paymentMode.toLowerCase();
    final paymentLabel = normalizedPayment.contains('credit')
        ? 'Credit'
        : (normalizedPayment.contains('upi') ||
              normalizedPayment.contains('online'))
        ? 'UPI'
        : l.translate('cash');
    final billLabel = normalizedPayment.contains('credit')
        ? 'CREDIT BILL'
        : (normalizedPayment.contains('upi') ||
              normalizedPayment.contains('online'))
        ? 'UPI BILL'
        : l.translate('cashBill').toUpperCase();
    // ── Per-GST-slab aggregation for proper CGST/SGST breakdown ──
    double billSubtotal = 0;
    // Map of gstPercent -> { subtotal, gstAmount }
    final Map<double, Map<String, double>> slabMap = {};

    for (var item in snapshot) {
      final double q = (item['qty'] as num?)?.toDouble() ?? 0;
      final double p = (item['price'] as num?)?.toDouble() ?? 0;
      final double g = (item['gstPercent'] as num?)?.toDouble() ?? 0;

      final double lineSub = q * p;
      billSubtotal += lineSub;

      if (withGst && g > 0) {
        final double lineGst = lineSub * (g / 100);
        slabMap.putIfAbsent(g, () => {'subtotal': 0, 'gst': 0});
        slabMap[g]!['subtotal'] = slabMap[g]!['subtotal']! + lineSub;
        slabMap[g]!['gst'] = slabMap[g]!['gst']! + lineGst;
      }
    }

    double totalGstAmount = slabMap.values.fold(
      0.0,
      (s, v) => s + (v['gst'] ?? 0),
    );
    final double finalGrandTotal = withGst
        ? double.parse((billSubtotal + totalGstAmount).toStringAsFixed(2))
        : double.parse(billSubtotal.toStringAsFixed(2));

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 80, 16, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header (Shop Details) ──
          if (shopLogo != null && shopLogo!.isNotEmpty) ...[
            Center(
              child: LowMemoryPerformance.memoryImage(
                base64Decode(shopLogo!),
                logicalSize: 60,
                devicePixelRatio:
                    MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2,
                width: 60,
                height: 60,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const SizedBox(),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          LiveTranslatedText(
            shopName.toUpperCase(),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 2),
          if (shopLocation.isNotEmpty)
            LiveTranslatedText(
              shopLocation,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: Colors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
          LiveTranslatedText(
            [
              if (shopPhone.isNotEmpty) '${l.translate('phone')}: $shopPhone',
              if (shopType.isNotEmpty) 'GSTin: $shopType',
            ].join(' | '),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 10,
              color: Colors.black,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),

          // ── Bill Label & Metadata ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: LiveTranslatedText(
                  billLabel,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  LiveTranslatedText(
                    '${l.translate('billNo')}: $billNumber',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              LiveTranslatedText(
                '${l.translate('date')}: $dateStr',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
              LiveTranslatedText(
                '${l.translate('time')}: $timeStr',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              LiveTranslatedText(
                '${l.translate('cashier')}: POS',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
              LiveTranslatedText(
                '${l.translate('counter')}: 1',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
              LiveTranslatedText(
                '${l.translate('serve')}: POS',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(thickness: 1, color: Colors.black87),

          // ── Table Header ──
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: LiveTranslatedText(
                    l.translate('description'),
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: LiveTranslatedText(
                    l.translate('mrp'),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: LiveTranslatedText(
                    l.translate('rate'),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: LiveTranslatedText(
                    l.translate('qty'),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: LiveTranslatedText(
                    l.translate('amt'),
                    textAlign: TextAlign.right,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(thickness: 1, color: Colors.black87),

          // ── Line Items (with Multi-language support) ──
          ...snapshot.map((item) {
            final double qty = item['qty'] ?? 0.0;
            final double rate = item['price'] ?? 0.0;
            final double discount = item['discount'] ?? 0.0;
            final double originalPrice = item['originalPrice'] ?? rate;
            final double mrp =
                originalPrice * 1.15; // Mock MRP based on original price
            final double amt = qty * rate;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LiveTranslatedText(
                              item['item'] ?? '',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.black,
                              ),
                            ),
                            LiveTranslatedText(
                              '(Disc Saved: Rs.${(discount * qty).toStringAsFixed(2)})',
                              style: GoogleFonts.poppins(
                                fontSize: 9,
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: LiveTranslatedText(
                          mrp.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: LiveTranslatedText(
                          rate.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: LiveTranslatedText(
                          qty.toStringAsFixed(0),
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: LiveTranslatedText(
                          amt.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const Divider(thickness: 1, color: Colors.black87),

          // ── Summary & Totals ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              LiveTranslatedText(
                'E & O.E., ${withGst ? '#Incl Gst' : '#Excl Gst'}',
                style: GoogleFonts.poppins(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
              LiveTranslatedText(
                '${l.translate('total')} : ${finalGrandTotal.toStringAsFixed(1)}',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiveTranslatedText(
                      '${l.translate('qty')} : ${snapshot.fold<double>(0, (p, c) => p + (c['qty'] ?? 0)).toStringAsFixed(0)}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Colors.black,
                      ),
                    ),
                    LiveTranslatedText(
                      '${l.translate('items')} : ${snapshot.length}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LiveTranslatedText(
                  '${l.translate('total')} : ${finalGrandTotal.toStringAsFixed(2)}',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              LiveTranslatedText(
                '${paymentLabel}     :',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
              const SizedBox(width: 20),
              LiveTranslatedText(
                totalAmount.toStringAsFixed(2),
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Removed Savings Widget

          // ── Footer ──
          LiveTranslatedText(
            l.translate('thankYouVisitAgain'),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 4),
          const Divider(thickness: 1, color: Colors.black26),
        ],
      ),
    );
  }
}

class _BillMeta extends StatelessWidget {
  const _BillMeta({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LiveTranslatedText(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white54,
            fontSize: 8,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        LiveTranslatedText(
          value,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Reusable bill total row widget
class _BillTotalRow extends StatelessWidget {
  const _BillTotalRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.fontSize = 11,
    this.labelColor,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final double fontSize;
  final Color? labelColor;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          LiveTranslatedText(
            label,
            style: GoogleFonts.poppins(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: labelColor ?? Colors.black87,
            ),
          ),
          LiveTranslatedText(
            value,
            style: GoogleFonts.poppins(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}

class _ZigzagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final path = Path();
    path.moveTo(0, size.height);
    double x = 0;
    const w = 12.0;
    while (x < size.width) {
      path.lineTo(x + w / 2, 0);
      path.lineTo(x + w, size.height);
      x += w;
    }
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, paint);
    // top fill (gradient header color)
    final topPaint = Paint()
      ..color = AppColors.brand
      ..style = PaintingStyle.fill;
    final topPath = Path();
    topPath.moveTo(0, 0);
    topPath.lineTo(size.width, 0);
    x = size.width;
    while (x > 0) {
      topPath.lineTo(x - w / 2, size.height);
      topPath.lineTo(x - w, 0);
      x -= w;
    }
    topPath.close();
    canvas.drawPath(topPath, topPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// GST Breakdown Row Helper (used in Total Card)
// ─────────────────────────────────────────────────────────────────────────────

class _TaxRow extends StatelessWidget {
  const _TaxRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.isLight = false,
    this.color,
  });

  final String label;
  final String value;
  final bool isBold;
  final bool isLight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? (isLight ? Colors.black54 : Colors.black87);
    final fontSize = isBold ? 14.0 : 11.5;
    final weight = (isBold || !isLight) ? FontWeight.w700 : FontWeight.w500;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        LiveTranslatedText(
          label,
          style: GoogleFonts.poppins(
            fontSize: fontSize,
            fontWeight: weight,
            color: textColor,
          ),
        ),
        LiveTranslatedText(
          value,
          style: GoogleFonts.poppins(
            fontSize: fontSize,
            fontWeight: weight,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

class _StickySecondaryBtn extends StatelessWidget {
  const _StickySecondaryBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null && !isLoading;
    return Material(
      color: enabled ? color.withValues(alpha: 0.08) : const Color(0xFFF3F4F6),
      borderRadius: BorderRadius.circular(AppRadii.input),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.input),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.input),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.25)
                  : const Color(0xFFE5E7EB),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: enabled ? color : const Color(0xFF9CA3AF),
              ),
              const SizedBox(height: 2),
              LiveTranslatedText(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: enabled ? color : const Color(0xFF9CA3AF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// â”€â”€ Bill Summary Metadata Chip â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Small info chip shown in the bill summary card for items/GST/discount
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? const Color(0xFF6B7280);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: chipColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: chipColor),
          const SizedBox(width: 4),
          LiveTranslatedText(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: chipColor,
            ),
          ),
        ],
      ),
    );
  }
}
