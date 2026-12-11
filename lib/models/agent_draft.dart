class AgentDraftField {
  final String key;
  final String label;
  final String type;
  final bool requiredField;
  dynamic value;
  final String state; // valid | missing | needs_check | ambiguous | invalid | optional
  final List<Map<String, dynamic>> options;
  final List<Map<String, dynamic>> candidates;
  final String? hint;
  final String? error;

  AgentDraftField({
    required this.key,
    required this.label,
    required this.type,
    required this.requiredField,
    this.value,
    required this.state,
    this.options = const [],
    this.candidates = const [],
    this.hint,
    this.error,
  });

  factory AgentDraftField.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'];
    final rawCands = json['candidates'];
    return AgentDraftField(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? json['key'] ?? '').toString(),
      type: (json['type'] ?? 'text').toString(),
      requiredField: json['required'] == true,
      value: json['value'],
      state: (json['state'] ?? 'valid').toString(),
      options: rawOpts is List
          ? rawOpts.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [],
      candidates: rawCands is List
          ? rawCands.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [],
      hint: json['hint']?.toString(),
      error: json['error']?.toString(),
    );
  }

  bool get isMissing =>
      state == 'missing' ||
      (requiredField && (value == null || value.toString().trim().isEmpty));

  bool get isAmbiguous => state == 'ambiguous' || state == 'needs_check';

  bool get isInvalid => state == 'invalid' || (error != null && error!.isNotEmpty);
}

class AgentDraftLineItem {
  int? productId;
  String productName;
  double? quantity;
  String? unit;
  double? unitPrice;
  double? unitCost;
  final List<String> missing;
  final List<Map<String, dynamic>> candidates;

  AgentDraftLineItem({
    this.productId,
    required this.productName,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.unitCost,
    this.missing = const [],
    this.candidates = const [],
  });

  factory AgentDraftLineItem.fromJson(Map<String, dynamic> json) {
    final rawMissing = json['missing'];
    final rawCands = json['candidates'];
    return AgentDraftLineItem(
      productId: json['product_id'] is num ? (json['product_id'] as num).toInt() : null,
      productName: (json['product_name'] ?? '').toString(),
      quantity: json['quantity'] is num
          ? (json['quantity'] as num).toDouble()
          : double.tryParse((json['quantity'] ?? '').toString()),
      unit: json['unit']?.toString(),
      unitPrice: json['unit_price'] is num
          ? (json['unit_price'] as num).toDouble()
          : double.tryParse((json['unit_price'] ?? '').toString()),
      unitCost: json['unit_cost'] is num
          ? (json['unit_cost'] as num).toDouble()
          : double.tryParse((json['unit_cost'] ?? '').toString()),
      missing: rawMissing is List ? rawMissing.map((e) => e.toString()).toList() : const [],
      candidates: rawCands is List
          ? rawCands.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [],
    );
  }

  double get effectivePrice => unitPrice ?? unitCost ?? 0.0;

  double effectivePriceFor({required bool purchaseOrder}) =>
      purchaseOrder ? (unitCost ?? 0.0) : (unitPrice ?? 0.0);

  double lineTotalFor({required bool purchaseOrder}) =>
      (quantity ?? 0.0) * effectivePriceFor(purchaseOrder: purchaseOrder);

  double get lineTotal => (quantity ?? 0.0) * effectivePrice;

  Map<String, dynamic> toJson() => {
        if (productId != null) 'product_id': productId,
        'product_name': productName,
        if (quantity != null) 'quantity': quantity,
        if (unit != null && unit!.isNotEmpty) 'unit': unit,
        if (unitPrice != null) 'unit_price': unitPrice,
        if (unitCost != null) 'unit_cost': unitCost,
      };
}

class AgentDraft {
  final String draftId;
  final String? conversationId;
  final String workflow;
  final String draftType;
  final String title;
  final String? note;
  final String status;
  final List<AgentDraftField> fields;
  final List<AgentDraftLineItem>? items;
  final List<Map<String, dynamic>>? steps;
  final List<String> missingFields;
  final List<Map<String, dynamic>> ambiguousFields;
  final List<Map<String, dynamic>> validationErrors;
  final bool requiresConfirmation;
  final String sourceChannel;
  final String? pendingActionId;
  final String? expiresAt;
  final bool isOfflineOnly;

  AgentDraft({
    required this.draftId,
    this.conversationId,
    required this.workflow,
    required this.draftType,
    required this.title,
    this.note,
    required this.status,
    required this.fields,
    this.items,
    this.steps,
    this.missingFields = const [],
    this.ambiguousFields = const [],
    this.validationErrors = const [],
    this.requiresConfirmation = true,
    this.sourceChannel = 'text',
    this.pendingActionId,
    this.expiresAt,
    this.isOfflineOnly = false,
  });

  factory AgentDraft.fromJson(Map<String, dynamic> json) {
    final rawFields = json['fields'];
    final rawItems = json['items'];
    final rawSteps = json['steps'];
    final rawMissing = json['missing_fields'];
    final rawAmb = json['ambiguous_fields'];
    final rawErrs = json['validation_errors'];

    return AgentDraft(
      draftId: (json['draft_id'] ?? '').toString(),
      conversationId: json['conversation_id']?.toString(),
      workflow: (json['workflow'] ?? json['draft_type'] ?? 'custom')
          .toString()
          .toLowerCase(),
      draftType: (json['draft_type'] ?? json['workflow'] ?? 'CUSTOM')
          .toString()
          .toUpperCase(),
      title: (json['title'] ?? 'Draft Action').toString(),
      note: json['note']?.toString(),
      status: (json['status'] ?? 'needs_input').toString(),
      fields: rawFields is List
          ? rawFields
              .whereType<Map>()
              .map((e) => AgentDraftField.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((e) => AgentDraftLineItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : null,
      steps: rawSteps is List
          ? rawSteps.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : null,
      missingFields:
          rawMissing is List ? rawMissing.map((e) => e.toString()).toList() : const [],
      ambiguousFields: rawAmb is List
          ? rawAmb.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [],
      validationErrors: rawErrs is List
          ? rawErrs.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [],
      requiresConfirmation: json['requires_confirmation'] != false,
      sourceChannel: (json['source_channel'] ?? 'text').toString(),
      pendingActionId: json['pending_action_id']?.toString(),
      expiresAt: json['expires_at']?.toString(),
      isOfflineOnly: json['is_offline_only'] == true,
    );
  }

  Map<String, dynamic> toValuesMap() {
    final map = <String, dynamic>{};
    for (final f in fields) {
      map[f.key] = f.value;
    }
    return map;
  }

  double computedTotal() {
    if (items != null) {
      final purchaseOrder = workflow == 'create_purchase_order' ||
          workflow == 'purchase_order';
      return items!.fold(
        0.0,
        (sum, item) =>
            sum + item.lineTotalFor(purchaseOrder: purchaseOrder),
      );
    }
    for (final f in fields) {
      if (f.key == 'amount' && f.value != null) {
        return double.tryParse(f.value.toString()) ?? 0.0;
      }
    }
    return 0.0;
  }
}

