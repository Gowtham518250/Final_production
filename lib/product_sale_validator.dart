import 'inventory_stock_helper.dart';

/// Structured outcome codes for centralized product identity, barcode,
/// ownership, stock, and price validation prior to local sale persistence.
enum ProductValidationStatus {
  valid,
  productNotFound,
  productNameMismatch,
  barcodeNotFound,
  barcodeMismatch,
  priceMismatch,
  productInactive,
  invalidQuantity,
  insufficientLocalStock,
  shopMismatch,
  catalogueUnavailable,
}

extension ProductValidationStatusCode on ProductValidationStatus {
  String get code {
    switch (this) {
      case ProductValidationStatus.valid:
        return 'VALID';
      case ProductValidationStatus.productNotFound:
        return 'PRODUCT_NOT_FOUND';
      case ProductValidationStatus.productNameMismatch:
        return 'PRODUCT_NAME_MISMATCH';
      case ProductValidationStatus.barcodeNotFound:
        return 'BARCODE_NOT_FOUND';
      case ProductValidationStatus.barcodeMismatch:
        return 'BARCODE_MISMATCH';
      case ProductValidationStatus.priceMismatch:
        return 'PRICE_MISMATCH';
      case ProductValidationStatus.productInactive:
        return 'PRODUCT_INACTIVE';
      case ProductValidationStatus.invalidQuantity:
        return 'INVALID_QUANTITY';
      case ProductValidationStatus.insufficientLocalStock:
        return 'INSUFFICIENT_LOCAL_STOCK';
      case ProductValidationStatus.shopMismatch:
        return 'SHOP_MISMATCH';
      case ProductValidationStatus.catalogueUnavailable:
        return 'CATALOGUE_UNAVAILABLE';
    }
  }
}

class ProductSaleValidationInput {
  final int? productId;
  final String productName;
  final String? scannedBarcode;
  final double sellingPrice;
  final double quantity;
  final double discountAmount;
  final Object? activeShopId;
  final Object? activeUserId;
  final bool allowNegativeStock;
  final bool isCustomItem;
  final bool priceOverrideAuthorized;
  final String? priceOverrideReason;
  final double? authorizedOverridePrice;
  final double pendingReservedQty;

  const ProductSaleValidationInput({
    this.productId,
    required this.productName,
    this.scannedBarcode,
    required this.sellingPrice,
    required this.quantity,
    this.discountAmount = 0.0,
    this.activeShopId,
    this.activeUserId,
    this.allowNegativeStock = false,
    this.isCustomItem = false,
    this.priceOverrideAuthorized = false,
    this.priceOverrideReason,
    this.authorizedOverridePrice,
    this.pendingReservedQty = 0.0,
  });

  ProductSaleValidationInput copyWith({
    int? productId,
    String? productName,
    String? scannedBarcode,
    double? sellingPrice,
    double? quantity,
    double? discountAmount,
    Object? activeShopId,
    Object? activeUserId,
    bool? allowNegativeStock,
    bool? isCustomItem,
    bool? priceOverrideAuthorized,
    String? priceOverrideReason,
    double? authorizedOverridePrice,
    double? pendingReservedQty,
  }) {
    return ProductSaleValidationInput(
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      scannedBarcode: scannedBarcode ?? this.scannedBarcode,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      quantity: quantity ?? this.quantity,
      discountAmount: discountAmount ?? this.discountAmount,
      activeShopId: activeShopId ?? this.activeShopId,
      activeUserId: activeUserId ?? this.activeUserId,
      allowNegativeStock: allowNegativeStock ?? this.allowNegativeStock,
      isCustomItem: isCustomItem ?? this.isCustomItem,
      priceOverrideAuthorized:
          priceOverrideAuthorized ?? this.priceOverrideAuthorized,
      priceOverrideReason: priceOverrideReason ?? this.priceOverrideReason,
      authorizedOverridePrice:
          authorizedOverridePrice ?? this.authorizedOverridePrice,
      pendingReservedQty: pendingReservedQty ?? this.pendingReservedQty,
    );
  }
}

class ProductValidationResult {
  final ProductValidationStatus status;
  final String message;
  final Map<String, dynamic>? matchedProduct;
  final int? resolvedProductId;
  final String? resolvedProductName;
  final String? resolvedBarcode;
  final double? catalogPrice;
  final double? validatedSellingPrice;
  final double? availableStock;

  const ProductValidationResult({
    required this.status,
    required this.message,
    this.matchedProduct,
    this.resolvedProductId,
    this.resolvedProductName,
    this.resolvedBarcode,
    this.catalogPrice,
    this.validatedSellingPrice,
    this.availableStock,
  });

  bool get isValid => status == ProductValidationStatus.valid;
  String get code => status.code;
}

class CartValidationResult {
  final bool isValid;
  final List<ProductValidationResult> itemResults;
  final ProductValidationResult? firstError;

  const CartValidationResult({
    required this.isValid,
    required this.itemResults,
    this.firstError,
  });

  String get message => firstError?.message ?? 'All items validated.';
  String get code => firstError?.code ?? ProductValidationStatus.valid.code;
}

/// Centralized, reusable frontend validator for manual, barcode, and AI/voice
/// billing workflows. Enforces product ID as primary identity, barcode as
/// lookup identifier (preserving leading zeros), product name consistency,
/// active status, shop ownership, local stock availability, and catalogue price
/// integrity before any sale is persisted locally or queued for sync.
class ProductSaleValidator {
  static const double _priceTolerance = 0.01;
  static const double _qtyTolerance = 1e-6;

  /// Normalizes barcodes while strictly preserving leading zeros.
  static String normalizeBarcode(Object? value) {
    return (value?.toString() ?? '')
        .trim()
        .replaceAll(RegExp(r'[\s-]+'), '')
        .toUpperCase();
  }

  /// Normalizes product names for consistency checks only (never for lookup).
  static String normalizeProductName(Object? value) {
    return (value?.toString() ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0900-\u0DFF]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static int? readProductId(Map<String, dynamic> product) {
    for (final key in const ['id', 'product_id', 'backend_id', 'server_id']) {
      final raw = product[key];
      if (raw == null) continue;
      final parsed = raw is int ? raw : int.tryParse(raw.toString().trim());
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  static String readProductName(Map<String, dynamic> product) {
    for (final key in const [
      'product_name',
      'name',
      'productName',
      'itemName',
      'title',
      'product',
    ]) {
      final value = (product[key] ?? '').toString().trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  /// Collects all known barcodes/SKUs for a catalogue product, preserving leading zeros.
  static Set<String> collectProductBarcodes(Map<String, dynamic> product) {
    final codes = <String>{};
    for (final key in const [
      'barcode',
      'bar_code',
      'barcode_number',
      'sku',
      'product_code',
      'item_code',
    ]) {
      final normalized = normalizeBarcode(product[key]);
      if (normalized.isNotEmpty) codes.add(normalized);
    }

    for (final listKey in const [
      'barcodes',
      'barcode_list',
      'additional_barcodes',
    ]) {
      final rawList = product[listKey];
      if (rawList is Iterable) {
        for (final entry in rawList) {
          final normalized = normalizeBarcode(entry);
          if (normalized.isNotEmpty) codes.add(normalized);
        }
      }
    }
    return codes;
  }

  static double? readCatalogPrice(Map<String, dynamic> product) {
    for (final key in const ['selling_price', 'unit_price', 'price']) {
      final raw = product[key];
      if (raw == null) continue;
      final parsed = raw is num
          ? raw.toDouble()
          : double.tryParse(raw.toString().trim());
      if (parsed != null && parsed.isFinite && parsed > 0) {
        return double.parse(parsed.toStringAsFixed(2));
      }
    }
    return null;
  }

  static bool hasExplicitStockField(Map<String, dynamic> product) {
    for (final key in const [
      'current_stock',
      'stock',
      'stock_quantity',
      'available_stock',
      'quantity',
      'qty',
    ]) {
      if (product.containsKey(key) && product[key] != null) {
        final parsed = double.tryParse(product[key].toString().trim());
        if (parsed != null && parsed.isFinite) return true;
      }
    }
    return false;
  }

  static bool isProductActive(Map<String, dynamic> product) {
    if (product['is_active'] == false || product['active'] == false) {
      return false;
    }
    if (product['is_deleted'] == true || product['deleted'] == true) {
      return false;
    }
    final status = (product['status'] ?? '').toString().trim().toLowerCase();
    if (status == 'inactive' || status == 'archived' || status == 'deleted') {
      return false;
    }
    return true;
  }

  static bool _matchesShopAndOwner(
    Map<String, dynamic> product, {
    Object? activeShopId,
    Object? activeUserId,
  }) {
    final normalizedActiveShop = _normalizeId(activeShopId);
    final productShop = _normalizeId(
      product['shop_id'] ?? product['shopId'] ?? product['store_id'],
    );
    if (normalizedActiveShop != null &&
        productShop != null &&
        normalizedActiveShop != productShop) {
      return false;
    }

    final normalizedActiveUser = _normalizeId(activeUserId);
    final productOwner = _normalizeId(
      product['owner_id'] ?? product['user_id'] ?? product['userId'],
    );
    if (normalizedActiveUser != null &&
        productOwner != null &&
        normalizedActiveUser != productOwner) {
      return false;
    }

    return true;
  }

  static String? _normalizeId(Object? value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    if (trimmed.isEmpty || trimmed == '0' || trimmed == 'null') return null;
    return trimmed;
  }

  static bool _isPlaceholderName(String name) {
    final lower = name.trim().toLowerCase();
    return lower.isEmpty || lower == 'unknown' || lower == 'unknown item';
  }

  static bool _namesAreConsistent(
    String submittedName,
    Map<String, dynamic> product,
  ) {
    final normSubmitted = normalizeProductName(submittedName);
    if (normSubmitted.isEmpty) return true;

    final candidates = <String>{};
    for (final key in const [
      'product_name',
      'name',
      'productName',
      'itemName',
      'title',
      'product',
    ]) {
      final norm = normalizeProductName(product[key]);
      if (norm.isNotEmpty) candidates.add(norm);
    }

    if (candidates.isEmpty) return true;
    return candidates.contains(normSubmitted);
  }

  static String _formatQty(double qty) {
    return qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toStringAsFixed(3);
  }

  /// Validates a single sale item against the locally cached catalogue.
  static ProductValidationResult validateItem(
    ProductSaleValidationInput input,
    List<Map<String, dynamic>>? catalogProducts,
  ) {
    final trimmedName = input.productName.trim();
    final normalizedBarcode = normalizeBarcode(input.scannedBarcode);
    final hasProductId = input.productId != null && input.productId! > 0;
    final hasBarcode = normalizedBarcode.isNotEmpty;

    if (!input.quantity.isFinite || input.quantity <= 0) {
      return ProductValidationResult(
        status: ProductValidationStatus.invalidQuantity,
        message:
            'Quantity must be greater than zero${trimmedName.isNotEmpty ? ' for "$trimmedName"' : ''}.',
      );
    }

    if (!input.sellingPrice.isFinite || input.sellingPrice <= 0) {
      return ProductValidationResult(
        status: ProductValidationStatus.priceMismatch,
        message:
            'Selling price must be greater than zero${trimmedName.isNotEmpty ? ' for "$trimmedName"' : ''}.',
      );
    }

    if (!input.discountAmount.isFinite || input.discountAmount < 0) {
      return ProductValidationResult(
        status: ProductValidationStatus.priceMismatch,
        message:
            'Discount cannot be negative${trimmedName.isNotEmpty ? ' for "$trimmedName"' : ''}.',
      );
    }

    final grossLine = double.parse(
      (input.sellingPrice * input.quantity).toStringAsFixed(2),
    );
    if (input.discountAmount > grossLine + _priceTolerance) {
      return ProductValidationResult(
        status: ProductValidationStatus.priceMismatch,
        message:
            'Discount ₹${input.discountAmount.toStringAsFixed(2)} exceeds line total ₹${grossLine.toStringAsFixed(2)}${trimmedName.isNotEmpty ? ' for "$trimmedName"' : ''}.',
      );
    }

    // Explicitly untracked custom items (no productId and no barcode) are
    // permitted only when they carry a valid non-placeholder name.
    if (input.isCustomItem && !hasProductId && !hasBarcode) {
      if (_isPlaceholderName(trimmedName)) {
        return const ProductValidationResult(
          status: ProductValidationStatus.productNotFound,
          message: 'Enter a valid product name before adding to bill.',
        );
      }
      return ProductValidationResult(
        status: ProductValidationStatus.valid,
        message: 'Custom item validated.',
        resolvedProductName: trimmedName,
        validatedSellingPrice: double.parse(
          input.sellingPrice.toStringAsFixed(2),
        ),
      );
    }

    if (catalogProducts == null || catalogProducts.isEmpty) {
      return const ProductValidationResult(
        status: ProductValidationStatus.catalogueUnavailable,
        message:
            'Local product catalogue is unavailable. Refresh inventory before billing catalog items.',
      );
    }

    // Neither productId nor barcode provided for a stock-tracked item:
    // NEVER match or guess products by name alone.
    if (!hasProductId && !hasBarcode) {
      return ProductValidationResult(
        status: ProductValidationStatus.productNotFound,
        message: trimmedName.isNotEmpty
            ? '"$trimmedName" must be selected from your catalogue or scanned by barcode.'
            : 'Select a valid product from your catalogue or scan its barcode.',
      );
    }

    Map<String, dynamic>? matched;

    if (hasProductId) {
      for (final product in catalogProducts) {
        if (readProductId(product) == input.productId) {
          matched = product;
          break;
        }
      }
      if (matched == null) {
        return ProductValidationResult(
          status: ProductValidationStatus.productNotFound,
          message:
              'Product ID ${input.productId}${trimmedName.isNotEmpty ? ' ("$trimmedName")' : ''} was not found in this shop\'s local catalogue.',
        );
      }
    } else if (hasBarcode) {
      for (final product in catalogProducts) {
        final codes = collectProductBarcodes(product);
        if (codes.contains(normalizedBarcode)) {
          matched = product;
          break;
        }
      }
      if (matched == null) {
        return ProductValidationResult(
          status: ProductValidationStatus.barcodeNotFound,
          message:
              'Barcode "$normalizedBarcode" does not match any product in your local catalogue.',
        );
      }
    }

    final resolvedId = readProductId(matched!);
    final catalogName = readProductName(matched);
    final productBarcodes = collectProductBarcodes(matched);

    // Shop / owner isolation check
    if (!_matchesShopAndOwner(
      matched,
      activeShopId: input.activeShopId,
      activeUserId: input.activeUserId,
    )) {
      return ProductValidationResult(
        status: ProductValidationStatus.shopMismatch,
        message:
            'Product "${catalogName.isNotEmpty ? catalogName : trimmedName}" belongs to a different shop and cannot be billed here.',
        matchedProduct: matched,
        resolvedProductId: resolvedId,
        resolvedProductName: catalogName,
      );
    }

    // Active status check
    if (!isProductActive(matched)) {
      return ProductValidationResult(
        status: ProductValidationStatus.productInactive,
        message:
            'Product "${catalogName.isNotEmpty ? catalogName : trimmedName}" is inactive and cannot be billed.',
        matchedProduct: matched,
        resolvedProductId: resolvedId,
        resolvedProductName: catalogName,
      );
    }

    // Barcode consistency check when productId and barcode are both supplied
    if (hasProductId && hasBarcode) {
      if (productBarcodes.isNotEmpty &&
          !productBarcodes.contains(normalizedBarcode)) {
        return ProductValidationResult(
          status: ProductValidationStatus.barcodeMismatch,
          message:
              'Barcode "$normalizedBarcode" does not belong to "${catalogName.isNotEmpty ? catalogName : trimmedName}".',
          matchedProduct: matched,
          resolvedProductId: resolvedId,
          resolvedProductName: catalogName,
        );
      }
      if (productBarcodes.isEmpty) {
        // Check if the barcode actually belongs to another product in the shop
        final belongsElsewhere = catalogProducts.any(
          (other) =>
              readProductId(other) != resolvedId &&
              collectProductBarcodes(other).contains(normalizedBarcode),
        );
        if (belongsElsewhere) {
          return ProductValidationResult(
            status: ProductValidationStatus.barcodeMismatch,
            message:
                'Barcode "$normalizedBarcode" belongs to a different product, not "${catalogName.isNotEmpty ? catalogName : trimmedName}".',
            matchedProduct: matched,
            resolvedProductId: resolvedId,
            resolvedProductName: catalogName,
          );
        }
        return ProductValidationResult(
          status: ProductValidationStatus.barcodeNotFound,
          message:
              'Barcode "$normalizedBarcode" is not registered for "${catalogName.isNotEmpty ? catalogName : trimmedName}".',
          matchedProduct: matched,
          resolvedProductId: resolvedId,
          resolvedProductName: catalogName,
        );
      }
    }

    // Product name consistency check
    if (!_isPlaceholderName(trimmedName) &&
        !_namesAreConsistent(trimmedName, matched)) {
      return ProductValidationResult(
        status: ProductValidationStatus.productNameMismatch,
        message:
            'Product name "$trimmedName" does not match catalogue item "$catalogName".',
        matchedProduct: matched,
        resolvedProductId: resolvedId,
        resolvedProductName: catalogName,
      );
    }

    // Selling price validation against catalogue price
    final catalogPrice = readCatalogPrice(matched);
    final roundedSelling = double.parse(input.sellingPrice.toStringAsFixed(2));
    if (catalogPrice != null &&
        (roundedSelling - catalogPrice).abs() > _priceTolerance) {
      final authorizedPrice = input.authorizedOverridePrice != null
          ? double.parse(input.authorizedOverridePrice!.toStringAsFixed(2))
          : null;
      final overrideMatches =
          input.priceOverrideAuthorized &&
          (authorizedPrice == null ||
              (roundedSelling - authorizedPrice).abs() <= _priceTolerance);
      if (!overrideMatches) {
        return ProductValidationResult(
          status: ProductValidationStatus.priceMismatch,
          message:
              'Price ₹${roundedSelling.toStringAsFixed(2)} does not match catalogue price ₹${catalogPrice.toStringAsFixed(2)} for "${catalogName.isNotEmpty ? catalogName : trimmedName}".',
          matchedProduct: matched,
          resolvedProductId: resolvedId,
          resolvedProductName: catalogName,
          catalogPrice: catalogPrice,
          validatedSellingPrice: roundedSelling,
        );
      }
    }

    // Local stock availability check
    double? availableStock;
    if (hasExplicitStockField(matched)) {
      availableStock = InventoryStockHelper.readStock(matched);
      final effectiveAvailable = availableStock - input.pendingReservedQty;
      if (!input.allowNegativeStock &&
          input.quantity > effectiveAvailable + _qtyTolerance) {
        return ProductValidationResult(
          status: ProductValidationStatus.insufficientLocalStock,
          message:
              'Insufficient stock for "${catalogName.isNotEmpty ? catalogName : trimmedName}". Available: ${_formatQty(effectiveAvailable < 0 ? 0 : effectiveAvailable)}, requested: ${_formatQty(input.quantity)}.',
          matchedProduct: matched,
          resolvedProductId: resolvedId,
          resolvedProductName: catalogName,
          catalogPrice: catalogPrice,
          validatedSellingPrice: roundedSelling,
          availableStock: availableStock,
        );
      }
    }

    final resolvedBarcode = hasBarcode
        ? normalizedBarcode
        : (productBarcodes.isNotEmpty ? productBarcodes.first : null);

    return ProductValidationResult(
      status: ProductValidationStatus.valid,
      message: 'Valid',
      matchedProduct: matched,
      resolvedProductId: resolvedId,
      resolvedProductName: catalogName.isNotEmpty ? catalogName : trimmedName,
      resolvedBarcode: resolvedBarcode,
      catalogPrice: catalogPrice,
      validatedSellingPrice: roundedSelling,
      availableStock: availableStock,
    );
  }

  /// Validates an entire cart/invoice, aggregating quantities across repeated
  /// lines of the same product so cumulative stock is enforced.
  static CartValidationResult validateCart(
    List<ProductSaleValidationInput> items,
    List<Map<String, dynamic>>? catalogProducts, {
    Object? activeShopId,
    Object? activeUserId,
    bool allowNegativeStock = false,
    Map<int, double> pendingReservedByProductId = const <int, double>{},
  }) {
    if (items.isEmpty) {
      const err = ProductValidationResult(
        status: ProductValidationStatus.invalidQuantity,
        message: 'Add at least one valid item before saving.',
      );
      return const CartValidationResult(
        isValid: false,
        itemResults: [err],
        firstError: err,
      );
    }

    final cumulativeCartQty = <int, double>{};
    final results = <ProductValidationResult>[];
    ProductValidationResult? firstError;

    for (final rawInput in items) {
      final preKeyId = rawInput.productId;
      final alreadyInCart = preKeyId != null && preKeyId > 0
          ? (cumulativeCartQty[preKeyId] ?? 0.0)
          : 0.0;
      final pending = preKeyId != null && preKeyId > 0
          ? (pendingReservedByProductId[preKeyId] ?? 0.0)
          : 0.0;

      final enriched = rawInput.copyWith(
        activeShopId: rawInput.activeShopId ?? activeShopId,
        activeUserId: rawInput.activeUserId ?? activeUserId,
        allowNegativeStock: rawInput.allowNegativeStock || allowNegativeStock,
        pendingReservedQty: rawInput.pendingReservedQty + alreadyInCart + pending,
      );

      final result = validateItem(enriched, catalogProducts);

      // If productId was resolved via barcode, re-check cumulative stock
      // against any earlier cart lines for the same resolvedProductId.
      var finalResult = result;
      final resolvedId = result.resolvedProductId;
      if (result.isValid &&
          resolvedId != null &&
          resolvedId > 0 &&
          (preKeyId == null || preKeyId <= 0)) {
        final priorQty = cumulativeCartQty[resolvedId] ?? 0.0;
        final resolvedPending = pendingReservedByProductId[resolvedId] ?? 0.0;
        if (priorQty > 0 || resolvedPending > 0) {
          finalResult = validateItem(
            enriched.copyWith(
              productId: resolvedId,
              pendingReservedQty: priorQty + resolvedPending,
            ),
            catalogProducts,
          );
        }
      }

      results.add(finalResult);
      if (finalResult.isValid && resolvedId != null && resolvedId > 0) {
        cumulativeCartQty[resolvedId] =
            (cumulativeCartQty[resolvedId] ?? 0.0) + rawInput.quantity;
      }
      firstError ??= finalResult.isValid ? null : finalResult;
    }

    return CartValidationResult(
      isValid: firstError == null,
      itemResults: results,
      firstError: firstError,
    );
  }
}
