import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sales_item.dart';
import '../services/voice_nlp_service.dart';
import '../../../inventory_sync_service.dart';
import '../../../local_storage_service.dart';
import '../../../sale_service.dart';
import '../../../sale_payment_policy.dart';
import '../../../api_client.dart';
import '../services/voice_billing_response_policy.dart';
import '../../../product_sale_validator.dart';

class SalesEntryProvider extends ChangeNotifier {
  List<SalesItem> entries = [];
  bool withTax = true;
  double paidAmount = 0.0;
  bool partialPaymentEnabled = false;
  bool isOnlinePayment = false;
  String? paymentStatus;
  String selectedPaymentMethod = 'Cash';

  bool isSaving = false;
  bool isGeneratingBill = false;
  bool isVoiceProcessing = false;
  // Ignore rapid duplicate starts; this is a UI-level guard only, while
  // accounting idempotency remains enforced by the sale/backend pipeline.
  bool _voiceRecordingInFlight = false;
  String? lastVoiceMessage;
  String? lastVoiceTranscript;
  String? lastVoiceInterpretation;
  List<SalesItem> lastVoiceDetectedItems = <SalesItem>[];

  final TextEditingController customerPhoneController = TextEditingController();
  final TextEditingController customerNameController = TextEditingController();

  String shopName = 'My Shop';
  String shopLocation = '';
  String shopType = '';
  String shopPhone = '';
  String shopEmail = '';
  String? _draftBillNumber;
  String? _draftSaleId;
  String? lastValidationError;
  String? lastCompletedBillNumber;
  String? lastCreditError;

  String? get draftBillNumber => _draftBillNumber;

  static int _entryIdSequence = 0;

  String _newEntryId() {
    _entryIdSequence += 1;
    return 'sale-entry-${DateTime.now().microsecondsSinceEpoch}-$_entryIdSequence';
  }

  SalesEntryProvider() {
    _initializeEmptyRow();
  }

  void _initializeEmptyRow() {
    entries.add(SalesItem(id: _newEntryId()));
    notifyListeners();
  }

  double _money(double value) => double.parse(value.toStringAsFixed(2));

  bool _hasValidItemName(SalesItem entry) {
    final name = entry.itemName.trim().toLowerCase();
    return name.isNotEmpty && name != 'unknown' && name != 'unknown item';
  }

  Iterable<SalesItem> get _namedEntries => entries.where(_hasValidItemName);

  double get subtotalAmount => _money(
    _namedEntries.fold<double>(0.0, (sum, entry) => sum + entry.subtotal),
  );

  double get totalDiscountAmount => _money(
    _namedEntries.fold<double>(0.0, (sum, entry) => sum + entry.discountAmount),
  );

  double get taxableSubtotalAmount => _money(
    _namedEntries.fold<double>(0.0, (sum, entry) => sum + entry.taxableAmount),
  );

  double get taxAmount => withTax
      ? _money(
          _namedEntries.fold<double>(
            0.0,
            (sum, entry) => sum + entry.totalGstAmount,
          ),
        )
      : 0.0;

  double get cgstAmount => _money(taxAmount / 2);
  double get sgstAmount => _money(taxAmount - cgstAmount);

  double get totalAmount => _money(taxableSubtotalAmount + taxAmount);

  void addEntry() {
    entries.add(SalesItem(id: _newEntryId()));
    notifyListeners();
  }

  void removeEntry(int index) {
    if (entries.length > 1) {
      entries.removeAt(index);
      notifyListeners();
    }
  }

  void updateEntry(int index, SalesItem newItem) {
    if (index >= 0 && index < entries.length) {
      entries[index] = newItem;
      notifyListeners();
    }
  }

  void toggleTax() {
    withTax = !withTax;
    notifyListeners();
  }

  void setOnlinePayment(bool value) {
    isOnlinePayment = value;
    notifyListeners();
  }

  bool _canUseOfflineVoiceFallback(String transcript, String languageCode) {
    final language = languageCode.trim().toLowerCase().replaceAll('_', '-');
    final baseLanguage = language.split('-').first;
    if (baseLanguage.isNotEmpty &&
        !{'auto', 'en', 'und'}.contains(baseLanguage)) {
      return false;
    }
    if (RegExp(r'[^\x00-\x7F]').hasMatch(transcript)) return false;
    const cues = {
      'rendu',
      'moodu',
      'nalugu',
      'biyyam',
      'biyam',
      'palu',
      'paalu',
      'noone',
      'kavali',
      'cheyyandi',
      'yaabhai',
      'iravai',
      'chawal',
      'chaval',
      'doodh',
      'dudh',
      'cheeni',
      'shakkar',
      'pachaas',
      'pachis',
      'kilolu',
      'rupay',
      'paani',
      'neeru',
      'thanni',
      'ennai',
      'nenu',
      'naaku',
      'naku',
      'ivvandi',
      'cheppandi',
    };
    final words = transcript.toLowerCase().split(RegExp(r'[^a-z0-9]+')).toSet();
    return words.intersection(cues).isEmpty;
  }

  /// Parse recognized speech through the authenticated backend Groq extractor.
  /// The endpoint only returns validated draft line items; it never submits a sale.
  Future<void> processVoiceCommand(
    String text, {
    String languageCode = 'auto',
  }) async {
    final transcript = text.trim();
    if (transcript.isEmpty) {
      lastVoiceMessage = 'I did not hear a product. Please try again.';
      notifyListeners();
      return;
    }

    isVoiceProcessing = true;
    lastVoiceMessage = null;
    lastVoiceTranscript = transcript;
    lastVoiceInterpretation = null;
    lastVoiceDetectedItems = <SalesItem>[];
    notifyListeners();

    try {
      final response = await ApiClient.postJson(
        ApiClient.voiceBillingParseEndpoint,
        {'transcript': transcript, 'language_code': languageCode},
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        dynamic errorBody;
        try {
          errorBody = jsonDecode(response.body);
        } catch (_) {
          errorBody = null;
        }
        final detail = errorBody is Map
            ? (errorBody['detail'] ?? errorBody['message'])?.toString().trim()
            : null;
        if (response.statusCode < 500) {
          // Do not feed rejected speech into the permissive offline parser.
          lastVoiceMessage = detail?.isNotEmpty == true
              ? detail!
              : 'Voice billing rejected this request (HTTP ${response.statusCode}). Please correct the speech or enter the item manually.';
          notifyListeners();
          return;
        }
        throw Exception(
          'Voice billing request failed (HTTP ${response.statusCode})',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Invalid voice billing response');
      }
      await _applyVoiceBillingPayload(Map<String, dynamic>.from(decoded));
      return;
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          'Groq voice billing unavailable; considering safe local parsing: $error',
        );
      }

      if (!_canUseOfflineVoiceFallback(transcript, languageCode)) {
        lastVoiceMessage =
            'Voice translation is unavailable, so I did not add this item or change stock. '
            'Reconnect and retry so the spoken product can be translated to English first.';
        notifyListeners();
        return;
      }

      // Offline fallback only processes English text. Unknown English products can
      // be added as custom lines, but only exact catalog matches get product IDs.
      try {
        // The local fallback is deliberately catalogue-blind. It may create
        // custom draft lines, but only a backend-authorized match may link stock.
        final localParsed = VoiceNlpService.parseMultipleItems(transcript);
        final safeItems = <SalesItem>[];
        final untrackedItems = <String>[];
        final missingPriceItems = <String>[];

        for (final item in localParsed) {
          final spokenName = (item['item'] ?? '').toString().trim();
          if (spokenName.isEmpty) continue;
          final quantity = double.tryParse((item['qty'] ?? '').toString()) ?? 1;
          final parsedPrice =
              double.tryParse((item['price'] ?? '').toString()) ?? 0;
          if (!quantity.isFinite ||
              quantity <= 0 ||
              !parsedPrice.isFinite ||
              parsedPrice < 0) {
            continue;
          }

          final price = parsedPrice > 0 ? parsedPrice : 0.0;
          untrackedItems.add(spokenName);
          if (price <= 0) missingPriceItems.add(spokenName);

          safeItems.add(
            SalesItem(
              id: _newEntryId(),
              itemName: spokenName,
              productId: null,
              catalogMatched: false,
              quantity: quantity,
              price: price,
            ),
          );
        }

        if (safeItems.isNotEmpty) {
          _appendVoiceDraftItems(safeItems);
          final notes = <String>[
            'Groq could not be reached. I added ${safeItems.length} English item(s) to the draft; verify before saving.',
            if (untrackedItems.isNotEmpty)
              'Not in inventory (no stock deduction): ${untrackedItems.take(4).join(', ')}.',
            if (missingPriceItems.isNotEmpty)
              'Enter a selling price for: ${missingPriceItems.take(4).join(', ')}.',
          ];
          lastVoiceMessage = notes.join(' ');
        } else {
          lastVoiceMessage =
              'Voice AI is temporarily unavailable, and no reliable product line was recognized. Please retry or enter it manually.';
        }
      } catch (fallbackError) {
        if (kDebugMode)
          debugPrint('Local voice billing fallback failed: $fallbackError');
        lastVoiceMessage =
            'Voice billing could not process this request. Please retry or enter the item manually.';
      }
      notifyListeners();
    } finally {
      isVoiceProcessing = false;
      notifyListeners();
    }
  }

  /// Recordings use Groq Whisper before catalog-grounded line-item extraction.
  /// This is one client upload; the backend performs transcription and parsing.
  Future<void> processVoiceRecording(
    String audioPath, {
    String languageCode = 'auto',
  }) async {
    if (_voiceRecordingInFlight || isVoiceProcessing) {
      lastVoiceMessage = 'Voice billing is already processing. Please wait.';
      notifyListeners();
      return;
    }

    _voiceRecordingInFlight = true;
    isVoiceProcessing = true;
    lastVoiceMessage = null;
    lastVoiceTranscript = null;
    lastVoiceInterpretation = null;
    lastVoiceDetectedItems = <SalesItem>[];
    notifyListeners();

    try {
      if (!await File(audioPath).exists()) {
        throw Exception(
          'The recording file could not be found. Please record again.',
        );
      }
      final filename = audioPath.split(Platform.pathSeparator).last;
      final multipartFile = await http.MultipartFile.fromPath(
        'audio',
        audioPath,
        filename: filename,
      );
      final streamedResponse = await ApiClient.postMultipart(
        ApiClient.voiceBillingAudioEndpoint,
        {'language_code': languageCode},
        files: [multipartFile],
        timeout: const Duration(seconds: 90),
      );
      final response = await http.Response.fromStream(streamedResponse);
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = decoded is Map
            ? (decoded['detail'] ?? decoded['message'])
            : null;
        final safeDetail = detail?.toString().trim();
        final fallback = switch (response.statusCode) {
          408 || 504 => 'Speech recognition timed out. Please record a shorter phrase.',
          429 => 'Voice billing is temporarily busy. Please wait a moment and retry.',
          502 || 503 => 'Voice recognition is temporarily unavailable. Please retry shortly.',
          401 || 403 => 'Your session or voice service authorization needs attention. Sign in again or contact the app administrator.',
          413 || 415 || 422 => 'The audio could not be accepted. Please record a shorter, clearer phrase and retry.',
          _ => 'Voice billing failed (HTTP ${response.statusCode}). Please retry or enter the item manually.',
        };
        throw Exception(safeDetail != null && safeDetail.isNotEmpty ? safeDetail : fallback);
      }
      if (decoded is! Map) {
        throw const FormatException(
          'Groq returned an invalid voice billing response.',
        );
      }
      await _applyVoiceBillingPayload(Map<String, dynamic>.from(decoded));
    } catch (error) {
      if (kDebugMode) debugPrint('Groq audio voice billing failed: $error');
      lastVoiceMessage = error
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
      if (lastVoiceMessage == null || lastVoiceMessage!.isEmpty) {
        lastVoiceMessage =
            'Voice billing could not process the recording. Please retry.';
      }
      notifyListeners();
    } finally {
      _voiceRecordingInFlight = false;
      isVoiceProcessing = false;
      notifyListeners();
    }
  }

  Future<void> _applyVoiceBillingPayload(Map<String, dynamic> decoded) async {
    final decodedTranscript = (decoded['transcript'] ?? '').toString().trim();
    if (decodedTranscript.isNotEmpty) {
      lastVoiceTranscript = decodedTranscript;
    }
    final interpreted = (decoded['interpreted_text_en'] ?? '')
        .toString()
        .trim();
    lastVoiceInterpretation = interpreted.isEmpty ? null : interpreted;

    // The backend's safety flags are authoritative. Do not auto-add any
    // line from a response that requires product, unit, quantity or price review.
    if (voiceBillingResponseNeedsManualReview(decoded)) {
      lastVoiceDetectedItems = <SalesItem>[];
      lastVoiceMessage = voiceBillingManualReviewMessage(decoded);
      notifyListeners();
      return;
    }

    final rawItems = decoded['items'];
    final parsedItems = <SalesItem>[];
    final priceWarningProducts = <String>[];
    final stockWarningProducts = <String>[];
    final untrackedProducts = <String>[];
    final missingPriceProducts = <String>[];
    final identityMismatchProducts = <String>[];

    List<Map<String, dynamic>> localCatalog = const <Map<String, dynamic>>[];
    Object? activeShopId;
    Object? activeUserId;
    try {
      localCatalog = await LocalStorageService.loadBackendProducts();
      final prefs = await SharedPreferences.getInstance();
      activeShopId =
          prefs.getInt('active_shop_id') ??
          prefs.getInt('shop_id') ??
          prefs.getString('shop_id');
      activeUserId = prefs.getInt('user_id') ?? prefs.getInt('userId');
    } catch (_) {}

    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final name =
            (raw['product_name_en'] ?? raw['product_name'] ?? raw['item'] ?? '')
                .toString()
                .trim();
        final quantity = double.tryParse(
          (raw['quantity'] ?? raw['qty'] ?? '').toString(),
        );
        final parsedPrice = double.tryParse(
          (raw['unit_price'] ?? raw['price'] ?? '').toString(),
        );
        final priceMissing = raw['price_missing'] == true;
        final confidence =
            double.tryParse((raw['confidence'] ?? '1').toString()) ?? 0;
        if (name.isEmpty ||
            quantity == null ||
            !quantity.isFinite ||
            quantity <= 0 ||
            !confidence.isFinite ||
            confidence < 0.72 ||
            (parsedPrice == null && !priceMissing) ||
            (parsedPrice != null &&
                (!parsedPrice.isFinite || parsedPrice < 0)) ||
            (parsedPrice != null && parsedPrice <= 0 && !priceMissing)) {
          continue;
        }

        final price = parsedPrice ?? 0.0;
        final rawProductId = int.tryParse((raw['product_id'] ?? '').toString());
        final rawBarcode =
            (raw['barcode'] ?? raw['sku'] ?? '').toString().trim();
        // A name or product_id alone is not catalogue authorization.
        // Require the backend's explicit positive match and a valid ID.
        var isCatalogMatched =
            raw['catalog_matched'] == true &&
            rawProductId != null &&
            rawProductId > 0;
        int? productId = isCatalogMatched ? rawProductId : null;
        double? catalogPrice;
        String? validatedBarcode = rawBarcode.isEmpty ? null : rawBarcode;

        if (isCatalogMatched && localCatalog.isNotEmpty) {
          final check = ProductSaleValidator.validateItem(
            ProductSaleValidationInput(
              productId: productId,
              productName: name,
              scannedBarcode: validatedBarcode,
              sellingPrice: price > 0 ? price : 1.0,
              quantity: quantity,
              activeShopId: activeShopId,
              activeUserId: activeUserId,
              allowNegativeStock: true,
            ),
            localCatalog,
          );
          if (check.status == ProductValidationStatus.productNotFound ||
              check.status == ProductValidationStatus.productNameMismatch ||
              check.status == ProductValidationStatus.barcodeMismatch ||
              check.status == ProductValidationStatus.barcodeNotFound ||
              check.status == ProductValidationStatus.shopMismatch ||
              check.status == ProductValidationStatus.productInactive) {
            isCatalogMatched = false;
            productId = null;
            identityMismatchProducts.add(name);
          } else {
            catalogPrice = check.catalogPrice;
            validatedBarcode = check.resolvedBarcode ?? validatedBarcode;
            if (check.status == ProductValidationStatus.priceMismatch) {
              priceWarningProducts.add(name);
            }
          }
        }

        if ((raw['price_warning'] ?? '').toString().trim().isNotEmpty &&
            !priceWarningProducts.contains(name)) {
          priceWarningProducts.add(name);
        }
        if (raw['stock_warning'] == true && productId != null) {
          stockWarningProducts.add(name);
        }
        if (productId == null && !identityMismatchProducts.contains(name)) {
          untrackedProducts.add(name);
        }
        if (priceMissing || price <= 0) missingPriceProducts.add(name);

        parsedItems.add(
          SalesItem(
            id: _newEntryId(),
            itemName: name,
            productId: productId,
            catalogMatched: isCatalogMatched,
            quantity: quantity,
            price: price,
            barcode: validatedBarcode,
            catalogPrice: catalogPrice,
          ),
        );
      }
    }

    lastVoiceDetectedItems = List<SalesItem>.unmodifiable(parsedItems);
    if (parsedItems.isNotEmpty) _appendVoiceDraftItems(parsedItems);

    final clarification = (decoded['clarification_question'] ?? '')
        .toString()
        .trim();
    final needsClarification = decoded['needs_clarification'] == true;
    if (parsedItems.isNotEmpty) {
      final reviewNotes = <String>[
        if (priceWarningProducts.isNotEmpty)
          'Verify price for: ${priceWarningProducts.take(3).join(', ')}.',
        if (stockWarningProducts.isNotEmpty)
          'Quantity exceeds recorded stock for: ${stockWarningProducts.take(3).join(', ')}.',
        if (identityMismatchProducts.isNotEmpty)
          'Catalogue mismatch (unlinked — verify manually): ${identityMismatchProducts.take(4).join(', ')}.',
        if (untrackedProducts.isNotEmpty)
          'Not in inventory (no stock deduction): ${untrackedProducts.take(4).join(', ')}.',
        if (missingPriceProducts.isNotEmpty)
          'Enter a selling price for: ${missingPriceProducts.take(4).join(', ')} before saving.',
      ].join(' ');
      final transcript = lastVoiceTranscript ?? '';
      final english = lastVoiceInterpretation ?? '';
      final heardPrefix = transcript.isEmpty ? '' : 'Heard: "$transcript". ';
      final englishPrefix = english.isEmpty ? '' : 'English: "$english". ';
      final confirmation =
          '${heardPrefix}${englishPrefix}Added ${parsedItems.length} item(s) to the sale draft. Check every product, quantity and price before saving. ${reviewNotes}'
              .trim();
      lastVoiceMessage = needsClarification && clarification.isNotEmpty
          ? '${confirmation} ${clarification}'.trim()
          : confirmation;
    } else {
      lastVoiceMessage = clarification.isNotEmpty
          ? clarification
          : 'I could not confidently identify a product and quantity. Please retry or enter the item manually.';
    }
    notifyListeners();
  }

  void _appendVoiceDraftItems(List<SalesItem> parsedItems) {
    if (entries.length == 1 && entries.first.itemName.trim().isEmpty) {
      entries.clear();
    }
    entries.addAll(parsedItems);
  }

  bool _validateSaleDraftPrices() {
    final unnamedWithValues = entries.where((entry) {
      if (_hasValidItemName(entry)) return false;
      return entry.price != 0 ||
          entry.discount != 0 ||
          entry.gst != 0 ||
          entry.quantity != 1;
    }).toList();
    if (unnamedWithValues.isNotEmpty) {
      lastVoiceMessage =
          'Enter an item name or clear the values from every unnamed bill row before saving.';
      notifyListeners();
      return false;
    }

    final incomplete = _namedEntries.where((entry) {
      return !entry.price.isFinite ||
          _money(entry.price) <= 0 ||
          !entry.quantity.isFinite ||
          entry.quantity <= 0 ||
          !entry.gst.isFinite ||
          entry.gst < 0 ||
          entry.gst > 100 ||
          !entry.discount.isFinite ||
          entry.discount < 0 ||
          entry.discount > entry.subtotal;
    }).toList();
    if (incomplete.isEmpty) return true;

    lastVoiceMessage =
        "Enter a positive selling price and quantity for: ${incomplete.take(4).map((entry) => entry.itemName).join(', ')} before saving.";
    notifyListeners();
    return false;
  }

  String _ensureDraftSaleId() {
    _draftSaleId ??= 'SALE_${DateTime.now().microsecondsSinceEpoch}';
    return _draftSaleId!;
  }

  Future<Map<String, dynamic>> _buildSaleLinePayload(SalesItem entry) async {
    final bool hasBarcode = (entry.barcode ?? '').trim().isNotEmpty;
    final int actualProductId;
    final bool stockTracked;
    if (!entry.isStockTracked) {
      // An explicitly untracked voice line must remain a custom invoice line.
      actualProductId = 0;
      stockTracked = false;
    } else if (entry.catalogMatched == true) {
      // Do not fall back to name matching if an authorized ID is invalid.
      actualProductId = entry.catalogAuthorizedProductId ?? 0;
      stockTracked = actualProductId > 0;
    } else if (entry.productId != null && entry.productId! > 0) {
      actualProductId = entry.productId!;
      stockTracked = true;
    } else if (hasBarcode) {
      actualProductId = 0;
      stockTracked = true;
    } else {
      // Never silently match or deduct stock by product name alone.
      actualProductId = 0;
      stockTracked = false;
    }

    final tax = withTax ? entry.totalGstAmount : 0.0;
    return <String, dynamic>{
      'itemName': entry.itemName.trim(),
      'product_name': entry.itemName.trim(),
      'product_id': actualProductId > 0 ? actualProductId : null,
      if (hasBarcode) 'barcode': entry.barcode!.trim(),
      if (entry.catalogPrice != null && entry.catalogPrice! > 0)
        'catalog_price': entry.catalogPrice,
      if (entry.priceOverrideAuthorized) 'price_override_authorized': true,
      if ((entry.priceOverrideReason ?? '').trim().isNotEmpty)
        'price_override_reason': entry.priceOverrideReason!.trim(),
      'stock_tracked': stockTracked,
      'is_custom_item': !stockTracked,
      'quantity': entry.billableQuantity,
      'price': entry.billablePrice,
      'gst': entry.effectiveGstRate,
      'gst_rate': entry.effectiveGstRate,
      'discount_amount': entry.discountAmount,
      'line_total': entry.taxableAmount,
      'tax_amount': tax,
      'total_with_tax': _money(entry.taxableAmount + tax),
    };
  }

  Future<bool> submitSale({bool refreshDashboard = true}) async {
    if (isSaving) return false;
    if (entries.isEmpty) return false;
    if (!_validateSaleDraftPrices()) return false;
    if (totalAmount <= 0) return false;

    isSaving = true;
    notifyListeners();

    try {
      await _ensureProductsAvailable();

      final itemsPayload = <Map<String, dynamic>>[];
      for (final entry in entries.where((entry) {
        final name = entry.itemName.trim().toLowerCase();
        return name.isNotEmpty &&
            name != 'unknown' &&
            name != 'unknown item' &&
            entry.price.isFinite &&
            _money(entry.price) > 0 &&
            entry.quantity.isFinite &&
            entry.quantity > 0;
      })) {
        itemsPayload.add(await _buildSaleLinePayload(entry));
      }

      if (itemsPayload.isEmpty) {
        print('No valid items to submit');
        return false;
      }

      final billNumber = await ensureDraftBillNumber();
      final recordedPaid = SalePaymentPolicy.resolvePaidAmount(
        totalAmount: totalAmount,
        enteredPaidAmount: partialPaymentEnabled ? paidAmount : 0,
        isBorrow: false,
        isCashPayment: selectedPaymentMethod != 'UPI',
        paymentConfirmed: selectedPaymentMethod != 'UPI' || isOnlinePayment,
      );
      lastValidationError = null;
      final result = await SaleService.submitSale(
        saleId: _ensureDraftSaleId(),
        items: itemsPayload,
        grandTotal: totalAmount,
        paidAmount: recordedPaid,
        customerName: customerNameController.text.trim(),
        customerPhone: customerPhoneController.text.trim(),
        withTax: withTax,
        totals: {
          'subtotal': taxableSubtotalAmount,
          'tax': taxAmount,
          'cgst': cgstAmount,
          'sgst': sgstAmount,
          'discount_total': totalDiscountAmount,
        },
        paymentMethod: selectedPaymentMethod,
        invoiceNumber: billNumber,
        refreshDashboard: refreshDashboard,
      );

      if (result['success'] == true) {
        lastCompletedBillNumber =
            (result['invoiceNumber'] ?? result['invoice_number'] ?? billNumber)
                .toString();
        _clearForm();
        return true;
      }
      lastValidationError = (result['message'] ?? result['error'] ?? '')
          .toString()
          .trim();
      if (lastValidationError != null && lastValidationError!.isNotEmpty) {
        lastVoiceMessage = lastValidationError;
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('Error submitting sale: $e');
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  String? _normalizeKhataPhone(String value) {
    var digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.isEmpty) return null;
    if (digits.length != 10 || !RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits)) {
      return null;
    }
    return digits;
  }

  Future<bool> saveAsCredit({bool refreshDashboard = true}) async {
    lastCreditError = null;
    if (isSaving) {
      lastCreditError = 'A sale is already being saved. Please wait.';
      return false;
    }
    if (entries.isEmpty) {
      lastCreditError = 'Add at least one item before saving a credit sale.';
      return false;
    }
    if (!_validateSaleDraftPrices()) {
      lastCreditError = 'Check the item quantities and prices before saving.';
      return false;
    }
    if (totalAmount <= 0) {
      lastCreditError = 'The credit sale total must be greater than zero.';
      return false;
    }

    final customerName = customerNameController.text.trim();
    final rawPhone = customerPhoneController.text.trim();
    final normalizedPhone = _normalizeKhataPhone(rawPhone);
    if (customerName.isEmpty) {
      lastCreditError = 'Enter the customer name for a Credit / Borrow sale.';
      return false;
    }
    if (rawPhone.isNotEmpty && normalizedPhone == null) {
      lastCreditError =
          'Enter a valid 10-digit Indian mobile number, or leave phone blank.';
      return false;
    }
    // Name-only customers are supported by Khata. When present, a phone is
    // stored in canonical 10-digit form so invoices and customer rows reconcile.
    final customerPhone = normalizedPhone ?? '';

    isSaving = true;
    notifyListeners();

    try {
      await _ensureProductsAvailable();

      final itemsPayload = <Map<String, dynamic>>[];
      for (final entry in entries.where((entry) {
        final name = entry.itemName.trim().toLowerCase();
        return name.isNotEmpty &&
            name != 'unknown' &&
            name != 'unknown item' &&
            entry.price.isFinite &&
            _money(entry.price) > 0 &&
            entry.quantity.isFinite &&
            entry.quantity > 0;
      })) {
        itemsPayload.add(await _buildSaleLinePayload(entry));
      }

      if (itemsPayload.isEmpty) {
        lastCreditError =
            'Add a valid product with a positive price and quantity.';
        return false;
      }

      final billNumber = await ensureDraftBillNumber();
      lastValidationError = null;
      final result = await SaleService.submitSale(
        saleId: _ensureDraftSaleId(),
        items: itemsPayload,
        grandTotal: totalAmount,
        paidAmount: 0.0,
        customerName: customerName,
        customerPhone: customerPhone,
        withTax: withTax,
        totals: {
          'subtotal': taxableSubtotalAmount,
          'tax': taxAmount,
          'cgst': cgstAmount,
          'sgst': sgstAmount,
          'discount_total': totalDiscountAmount,
        },
        paymentMethod: 'Credit',
        isBorrow: true,
        invoiceNumber: billNumber,
        refreshDashboard: refreshDashboard,
      );

      if (result['success'] == true) {
        lastCompletedBillNumber =
            (result['invoiceNumber'] ?? result['invoice_number'] ?? billNumber)
                .toString();
        // The invoice/sale record is the single source of truth for outstanding
        // credit. Do not also append the same debt to a separate local ledger:
        // that mirror could drift, inflate customer credit limits, or be counted
        // again by older screens after retries/restoration.
        _clearForm();
        return true;
      }

      lastCreditError =
          (result['message'] ??
                  result['error'] ??
                  'Credit sale could not be saved. Please try again.')
              .toString()
              .trim();
      if (lastCreditError!.isEmpty) {
        lastCreditError = 'Credit sale could not be saved. Please try again.';
      }
      return false;
    } catch (e) {
      lastCreditError =
          'Credit sale could not be saved. Check your connection and try again.';
      if (kDebugMode) debugPrint('Error saving sale as credit: $e');
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  void _clearForm() {
    entries.clear();
    customerNameController.clear();
    customerPhoneController.clear();
    paidAmount = 0.0;
    partialPaymentEnabled = false;
    _draftBillNumber = null;
    _draftSaleId = null;
    lastValidationError = null;
    _initializeEmptyRow();
  }

  @override
  void dispose() {
    customerNameController.dispose();
    customerPhoneController.dispose();
    super.dispose();
  }

  Future<int> _lookupProductIdByName(String productName) async {
    try {
      final products = await LocalStorageService.loadBackendProducts();

      if (products == null || products.isEmpty) {
        if (kDebugMode)
          debugPrint(
            '⚠️ No products in local storage - product lookup will fail',
          );
        return 0;
      }

      String normalize(String value) => value
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final normalizedName = normalize(productName);
      for (var product in products) {
        final productDbName = normalize(
          (product['product_name'] ?? product['name'] ?? '').toString(),
        );
        if (productDbName.isNotEmpty && productDbName == normalizedName) {
          return int.tryParse(
                (product['id'] ?? product['product_id'] ?? '').toString(),
              ) ??
              0;
        }
      }

      if (kDebugMode)
        debugPrint(
          '⚠️ Could not find product_id for product name: $productName',
        );
      return 0;
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Error looking up product_id: $e');
      return 0;
    }
  }

  Future<void> _ensureProductsAvailable() async {
    try {
      final products = await LocalStorageService.loadBackendProducts();
      if (products.isEmpty) {
        if (kDebugMode)
          debugPrint('🔄 No products found, forcing inventory refresh...');
        await InventorySyncService.refreshAllInventory();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Failed to ensure products available: $e');
    }
  }

  void setPaymentMethod(String method) {
    selectedPaymentMethod = method;
    isOnlinePayment = method == 'UPI';
    notifyListeners();
  }

  void setPartialPaymentEnabled(bool value) {
    partialPaymentEnabled = value;
    if (!value) paidAmount = 0.0;
    notifyListeners();
  }

  void setPaidAmount(double value) {
    if (!value.isFinite || value < 0) {
      paidAmount = 0.0;
    } else {
      paidAmount = _money(value.clamp(0.0, totalAmount).toDouble());
    }
    notifyListeners();
  }

  /// Reuse the same customer-facing number for preview, saving, printing and sharing.
  /// This calculates the next number without persisting it — the counter is only
  /// incremented on successful save to prevent gaps when users cancel after preview.
  Future<String> ensureDraftBillNumber() async {
    if (_draftBillNumber != null && _draftBillNumber!.isNotEmpty)
      return _draftBillNumber!;

    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
    final key = userId > 0 ? 'last_bill_number_$userId' : 'last_bill_number';
    var current = prefs.getInt(key) ?? 0;

    // Include existing local invoices so clearing app cache preferences cannot restart numbering.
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
        final sequence = int.tryParse(match?.group(1) ?? '') ?? 0;
        if (sequence > current) current = sequence;
      }
    } catch (error) {
      if (kDebugMode) debugPrint('Could not read local bill history: $error');
    }

    // The backend sequence wins when reachable; local/offline billing still works if it is not.
    try {
      final response = await ApiClient.getJson(
        '/api/invoices/next-bill-number',
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final sequence =
              int.tryParse(decoded['highest_bill_number']?.toString() ?? '0') ??
              0;
          if (sequence > current) current = sequence;
        }
      }
    } catch (error) {
      if (kDebugMode)
        debugPrint(
          'Backend bill sequence unavailable; using local sequence: $error',
        );
    }

    // Calculate next number but do NOT persist it — persist only on successful save
    final next = current + 1;
    _draftBillNumber = 'BILL-' + next.toString().padLeft(4, '0');
    notifyListeners();
    return _draftBillNumber!;
  }

  /// Commit the draft bill number to persistent storage after successful save.
  /// Call this only after the sale is durably saved locally to prevent gaps.
  Future<void> commitBillNumber() async {
    if (_draftBillNumber == null || _draftBillNumber!.isEmpty) return;

    final match = RegExp(r'BILL-(\d+)').firstMatch(_draftBillNumber!);
    if (match == null) return;

    final sequence = int.tryParse(match.group(1) ?? '') ?? 0;
    if (sequence <= 0) return;

    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
    final key = userId > 0 ? 'last_bill_number_$userId' : 'last_bill_number';

    await prefs.setInt(key, sequence);
    if (userId <= 0) {
      await prefs.setInt('last_bill_number', sequence);
    }
  }


  Future<void> generateBillPreview() async {
    isGeneratingBill = true;
    notifyListeners();
    try {
      await ensureDraftBillNumber();
    } finally {
      isGeneratingBill = false;
      notifyListeners();
    }
  }
}
