class SalesItem {
  final String id;
  /// Canonical English/catalogue name used for saving and inventory operations.
  final String itemName;
  /// Display-only localized name returned by the backend for the selected voice language.
  final String displayName;
  /// Exact phrase retained from the original speech transcript.
  final String spokenProductName;
  final String displayLanguage;
  /// Candidate product name and ID are suggestions only until identity is reviewed.
  final String? catalogProductName;
  final int? catalogCandidateId;
  final String identityStatus;
  final bool identityNeedsConfirmation;
  final bool identityReviewed;
  final bool quantityNeedsConfirmation;
  final bool quantityReviewed;
  final bool priceNeedsConfirmation;
  final bool priceReviewed;
  final bool interpretationNeedsConfirmation;
  final bool interpretationReviewed;
  final bool isVoiceGenerated;
  final int? productId;
  final double quantity;
  final double price;
  final double gst;
  final double discount;

  const SalesItem({
    required this.id,
    this.itemName = '',
    this.displayName = '',
    this.spokenProductName = '',
    this.displayLanguage = '',
    this.catalogProductName,
    this.catalogCandidateId,
    this.identityStatus = 'manual',
    this.identityNeedsConfirmation = false,
    this.identityReviewed = true,
    this.quantityNeedsConfirmation = false,
    this.quantityReviewed = true,
    this.priceNeedsConfirmation = false,
    this.priceReviewed = true,
    this.interpretationNeedsConfirmation = false,
    this.interpretationReviewed = true,
    this.isVoiceGenerated = false,
    this.productId,
    this.quantity = 1.0,
    this.price = 0.0,
    this.gst = 0.0,
    this.discount = 0.0,
  });

  SalesItem copyWith({
    String? itemName,
    String? displayName,
    String? spokenProductName,
    String? displayLanguage,
    String? catalogProductName,
    int? catalogCandidateId,
    String? identityStatus,
    bool? identityNeedsConfirmation,
    bool? identityReviewed,
    bool? quantityNeedsConfirmation,
    bool? quantityReviewed,
    bool? priceNeedsConfirmation,
    bool? priceReviewed,
    bool? interpretationNeedsConfirmation,
    bool? interpretationReviewed,
    bool? isVoiceGenerated,
    int? productId,
    bool clearProductId = false,
    bool clearCatalogCandidateId = false,
    double? quantity,
    double? price,
    double? gst,
    double? discount,
  }) {
    final nameChanged = itemName != null && itemName != this.itemName;
    return SalesItem(
      id: id,
      itemName: itemName ?? this.itemName,
      displayName: nameChanged ? '' : (displayName ?? this.displayName),
      spokenProductName: nameChanged ? '' : (spokenProductName ?? this.spokenProductName),
      displayLanguage: nameChanged ? '' : (displayLanguage ?? this.displayLanguage),
      catalogProductName: nameChanged ? null : (catalogProductName ?? this.catalogProductName),
      catalogCandidateId: nameChanged || clearCatalogCandidateId
          ? null
          : (catalogCandidateId ?? this.catalogCandidateId),
      identityStatus: nameChanged ? 'manual' : (identityStatus ?? this.identityStatus),
      identityNeedsConfirmation: nameChanged
          ? false
          : (identityNeedsConfirmation ?? this.identityNeedsConfirmation),
      identityReviewed: identityReviewed ?? this.identityReviewed,
      quantityNeedsConfirmation: quantityNeedsConfirmation ?? this.quantityNeedsConfirmation,
      quantityReviewed: quantityReviewed ?? this.quantityReviewed,
      priceNeedsConfirmation: priceNeedsConfirmation ?? this.priceNeedsConfirmation,
      priceReviewed: priceReviewed ?? this.priceReviewed,
      interpretationNeedsConfirmation:
          interpretationNeedsConfirmation ?? this.interpretationNeedsConfirmation,
      interpretationReviewed: interpretationReviewed ?? this.interpretationReviewed,
      // Keep voice provenance after a rename so sale submission never falls back
      // to an automatic catalogue lookup for a manually edited spoken item.
      isVoiceGenerated: isVoiceGenerated ?? this.isVoiceGenerated,
      // If the cashier edits the product name, discard all old catalogue identity.
      productId: clearProductId || nameChanged ? null : (productId ?? this.productId),
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
      gst: gst ?? this.gst,
      discount: discount ?? this.discount,
    );
  }

  static double _money(double value) =>
      double.parse(value.toStringAsFixed(2));

  double get billableQuantity {
    if (!quantity.isFinite || quantity <= 0) return 0.0;
    return double.parse(quantity.toStringAsFixed(3));
  }

  double get billablePrice {
    if (!price.isFinite || price <= 0) return 0.0;
    return _money(price);
  }

  double get subtotal {
    if (billableQuantity <= 0 || billablePrice <= 0) return 0.0;
    return _money(billableQuantity * billablePrice);
  }

  double get discountAmount {
    if (!discount.isFinite || discount <= 0) return 0.0;
    return _money(discount.clamp(0.0, subtotal).toDouble());
  }

  double get taxableAmount =>
      _money((subtotal - discountAmount).clamp(0.0, double.infinity).toDouble());

  double get effectiveGstRate {
    if (!gst.isFinite || gst <= 0) return 0.0;
    return gst.clamp(0.0, 100.0).toDouble();
  }

  double get totalGstAmount => _money(taxableAmount * effectiveGstRate / 100);

  double get finalAmount => _money(taxableAmount + totalGstAmount);

  bool get hasUnreviewedVoiceEvidence =>
      (identityNeedsConfirmation && !identityReviewed) ||
      (quantityNeedsConfirmation && !quantityReviewed) ||
      (priceNeedsConfirmation && !priceReviewed) ||
      (interpretationNeedsConfirmation && !interpretationReviewed);
}
