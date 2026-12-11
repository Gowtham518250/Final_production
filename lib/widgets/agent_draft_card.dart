import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/agent_draft.dart';

typedef DraftSaveCallback = Future<void> Function(
  AgentDraft draft,
  Map<String, dynamic> values,
  List<Map<String, dynamic>>? items,
);
typedef DraftActionCallback = Future<void> Function(AgentDraft draft);

class AgentDraftCard extends StatefulWidget {
  final AgentDraft draft;
  final bool isBusy;
  final DraftSaveCallback onSave;
  final DraftSaveCallback onValidate;
  final DraftSaveCallback onApproveAndExecute;
  final DraftActionCallback onCancel;

  const AgentDraftCard({
    super.key,
    required this.draft,
    required this.isBusy,
    required this.onSave,
    required this.onValidate,
    required this.onApproveAndExecute,
    required this.onCancel,
  });

  @override
  State<AgentDraftCard> createState() => _AgentDraftCardState();
}

class _AgentDraftCardState extends State<AgentDraftCard> {
  static const Color _primary = Color(0xFF4F46E5);
  static const Color _emerald = Color(0xFF059669);
  static const Color _amber = Color(0xFFD97706);
  static const Color _danger = Color(0xFFDC2626);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _muted = Color(0xFF475569);
  static const Color _border = Color(0xFFE2E8F0);

  late Map<String, dynamic> _values;
  List<AgentDraftLineItem>? _items;
  final Map<String, TextEditingController> _controllers = {};
  final Map<AgentDraftLineItem, TextEditingController> _itemNameControllers = {};
  final Map<AgentDraftLineItem, TextEditingController> _itemQuantityControllers = {};
  final Map<AgentDraftLineItem, TextEditingController> _itemPriceControllers = {};
  final Map<AgentDraftLineItem, TextEditingController> _itemCostControllers = {};

  bool get _isPurchaseOrder =>
      widget.draft.workflow == 'create_purchase_order' ||
      widget.draft.workflow == 'purchase_order';

  @override
  void initState() {
    super.initState();
    _syncFromDraft();
  }

  @override
  void didUpdateWidget(covariant AgentDraftCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draft, widget.draft)) {
      _disposeControllers();
      _disposeItemControllers();
      _syncFromDraft();
    }
  }

  void _syncFromDraft() {
    _values = widget.draft.toValuesMap();
    _items = widget.draft.items
        ?.map((i) => AgentDraftLineItem(
              productId: i.productId,
              productName: i.productName,
              quantity: i.quantity,
              unit: i.unit,
              unitPrice: i.unitPrice,
              unitCost: i.unitCost,
              missing: i.missing,
              candidates: i.candidates,
            ))
        .toList();
    for (final f in widget.draft.fields) {
      if (f.type != 'select') {
        _controllers[f.key] = TextEditingController(
          text: f.value?.toString() ?? '',
        );
      }
    }
    for (final item in _items ?? const <AgentDraftLineItem>[]) {
      _ensureItemControllers(item);
    }
  }

  void _ensureItemControllers(AgentDraftLineItem item) {
    _itemNameControllers.putIfAbsent(item, () => TextEditingController(text: item.productName));
    _itemQuantityControllers.putIfAbsent(item, () => TextEditingController(text: item.quantity?.toString() ?? ''));
    _itemPriceControllers.putIfAbsent(item, () => TextEditingController(text: item.unitPrice?.toString() ?? ''));
    _itemCostControllers.putIfAbsent(item, () => TextEditingController(text: item.unitCost?.toString() ?? ''));
  }

  void _disposeItemControllers([AgentDraftLineItem? item]) {
    final maps = [
      _itemNameControllers,
      _itemQuantityControllers,
      _itemPriceControllers,
      _itemCostControllers,
    ];
    for (final controllers in maps) {
      if (item == null) {
        for (final controller in controllers.values) {
          controller.dispose();
        }
        controllers.clear();
      } else {
        controllers.remove(item)?.dispose();
      }
    }
  }

  void _disposeControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
  }

  @override
  void dispose() {
    _disposeControllers();
    _disposeItemControllers();
    super.dispose();
  }

  List<Map<String, dynamic>>? _serializedItems() =>
      _items?.map((e) => e.toJson()).toList();

  double _liveTotal() {
    if (_items != null) {
      return _items!.fold(
        0.0,
        (sum, item) => sum + item.lineTotalFor(purchaseOrder: _isPurchaseOrder),
      );
    }
    return double.tryParse((_values['amount'] ?? '').toString()) ?? 0.0;
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'ready':
      case 'approved':
      case 'executed':
        return _emerald;
      case 'expired':
      case 'failed':
      case 'cancelled':
        return _danger;
      default:
        return _amber;
    }
  }

  String _statusLabel(String status) {
    if (widget.draft.isOfflineOnly) return 'Offline Draft';
    switch (status) {
      case 'needs_input':
        return 'Needs Input';
      case 'ready':
        return 'Ready';
      case 'approved':
        return 'Approved';
      case 'executed':
        return 'Executed';
      case 'expired':
        return 'Expired';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status.toUpperCase();
    }
  }

  Widget _buildField(AgentDraftField field) {
    final isMissing = field.isMissing;
    final isInvalid = field.isInvalid;
    final isAmbiguous = field.isAmbiguous;
    final canEdit = !widget.isBusy && !widget.draft.isOfflineOnly;
    final borderColor = isInvalid
        ? _danger
        : (isMissing || isAmbiguous)
            ? _amber
            : _border;

    Widget input;
    if (field.type == 'select' && field.options.isNotEmpty) {
      final currentVal = _values[field.key]?.toString();
      final validOpt = field.options.any((o) => o['value']?.toString() == currentVal)
          ? currentVal
          : null;
      input = DropdownButtonFormField<String>(
        value: validOpt,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: field.label + (field.requiredField ? ' *' : ''),
          helperText: field.error ?? field.hint,
          helperStyle: GoogleFonts.inter(
            fontSize: 11,
            color: isInvalid ? _danger : _muted,
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor, width: isMissing ? 1.5 : 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _primary, width: 1.6),
          ),
        ),
        items: field.options
            .map((opt) => DropdownMenuItem<String>(
                  value: opt['value']?.toString(),
                  child: Text(
                    (opt['label'] ?? opt['value'] ?? '').toString(),
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 13, color: _ink),
                  ),
                ))
            .toList(),
        onChanged: !canEdit
            ? null
            : (val) => setState(() => _values[field.key] = val),
      );
    } else {
      final ctrl = _controllers.putIfAbsent(
        field.key,
        () => TextEditingController(text: field.value?.toString() ?? ''),
      );
      final keyboardType = field.type == 'phone'
          ? TextInputType.phone
          : (field.type == 'number' || field.type == 'money')
              ? const TextInputType.numberWithOptions(decimal: true)
              : field.type == 'multiline'
                  ? TextInputType.multiline
                  : TextInputType.text;
      input = TextFormField(
        controller: ctrl,
        enabled: canEdit,
        keyboardType: keyboardType,
        maxLines: field.type == 'multiline' ? 3 : 1,
        style: GoogleFonts.inter(fontSize: 13.5, color: _ink),
        decoration: InputDecoration(
          labelText: field.label + (field.requiredField ? ' *' : ''),
          prefixText: field.type == 'money' ? '₹ ' : null,
          helperText: field.error ?? (isMissing ? 'Required field' : field.hint),
          helperStyle: GoogleFonts.inter(
            fontSize: 11,
            color: isInvalid
                ? _danger
                : isMissing
                    ? _amber
                    : _muted,
          ),
          filled: true,
          fillColor: isMissing ? const Color(0xFFFFFBEB) : Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor, width: isMissing ? 1.5 : 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _primary, width: 1.6),
          ),
        ),
        onChanged: (val) => setState(() => _values[field.key] = val),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          input,
          if (field.candidates.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: field.candidates.map((cand) {
                final label = (cand['label'] ?? cand['value'] ?? '').toString();
                return ActionChip(
                  label: Text(label, style: GoogleFonts.inter(fontSize: 11.5)),
                  backgroundColor: const Color(0xFFEEF2FF),
                  side: const BorderSide(color: _primary, width: 0.8),
                  onPressed: !canEdit
                      ? null
                      : () {
                          setState(() {
                            final isCustomerCandidate =
                                cand.containsKey('customer_name') ||
                                cand.containsKey('customer_phone');
                            if (isCustomerCandidate) {
                              if (cand['customer_name'] != null) {
                                _values['customer_name'] = cand['customer_name'];
                                _controllers['customer_name']?.text = cand['customer_name'].toString();
                              }
                              if (cand['customer_phone'] != null) {
                                _values['customer_phone'] = cand['customer_phone'];
                                _controllers['customer_phone']?.text = cand['customer_phone'].toString();
                              }
                            } else if (cand['product_id'] != null) {
                              _values['product_id'] = cand['product_id'].toString();
                              if (cand['product_name'] != null) {
                                _values['product_name'] = cand['product_name'];
                                _controllers['product_name']?.text = cand['product_name'].toString();
                              }
                            } else if (field.type != 'select') {
                              _values[field.key] = cand['value'];
                              _controllers[field.key]?.text = cand['value']?.toString() ?? '';
                            } else {
                              _values[field.key] = cand['value']?.toString();
                            }
                          });
                        },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsSection() {
    final items = _items!;
    final isPo = _isPurchaseOrder;
    final canEditItems = !widget.isBusy && !widget.draft.isOfflineOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Items (${items.length})',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            TextButton.icon(
              onPressed: !canEditItems
                  ? null
                  : () {
                      setState(() {
                        final item = AgentDraftLineItem(productName: '');
                        items.add(item);
                        _ensureItemControllers(item);
                      });
                    },
              icon: const Icon(Icons.add_circle_outline, size: 16),
              label: const Text('Add item'),
            ),
          ],
        ),
        for (int idx = 0; idx < items.length; idx++) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: items[idx].missing.isNotEmpty ? _amber : _border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ObjectKey(_itemNameControllers[items[idx]]!),
                        controller: _itemNameControllers[items[idx]],
                        enabled: canEditItems,
                        decoration: InputDecoration(
                          labelText: 'Product *',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onChanged: (v) => setState(() => items[idx].productName = v),
                      ),
                    ),
                    if (items.length > 1)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: _danger, size: 20),
                        onPressed: !canEditItems
                            ? null
                            : () => setState(() {
                                final removed = items.removeAt(idx);
                                _disposeItemControllers(removed);
                              }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ObjectKey(_itemQuantityControllers[items[idx]]!),
                        controller: _itemQuantityControllers[items[idx]],
                        enabled: canEditItems,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Qty *',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onChanged: (v) => setState(
                          () => items[idx].quantity = double.tryParse(v),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: ObjectKey(isPo
                            ? _itemCostControllers[items[idx]]!
                            : _itemPriceControllers[items[idx]]!),
                        controller: isPo
                            ? _itemCostControllers[items[idx]]
                            : _itemPriceControllers[items[idx]],
                        enabled: canEditItems,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: isPo ? 'Unit Cost *' : 'Price *',
                          prefixText: '₹ ',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onChanged: (v) => setState(() {
                          final parsed = double.tryParse(v);
                          if (isPo) {
                            items[idx].unitCost = parsed;
                          } else {
                            items[idx].unitPrice = parsed;
                          }
                        }),
                      ),
                    ),
                  ],
                ),
                if (items[idx].candidates.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: items[idx].candidates.map((cand) {
                      return ActionChip(
                        label: Text(
                          (cand['label'] ?? cand['product_name'] ?? '').toString(),
                          style: GoogleFonts.inter(fontSize: 11),
                        ),
                        onPressed: !canEditItems
                            ? null
                            : () {
                                setState(() {
                                  items[idx].productId =
                                      (cand['product_id'] as num?)?.toInt();
                                  items[idx].productName =
                                      (cand['product_name'] ?? '').toString();
                                  _itemNameControllers[items[idx]]?.text =
                                      items[idx].productName;
                                  if (isPo) {
                                    final cost = cand['unit_cost'];
                                    if (cost is num && (items[idx].unitCost ?? 0) <= 0) {
                                      items[idx].unitCost = cost.toDouble();
                                      _itemCostControllers[items[idx]]?.text = cost.toString();
                                    }
                                  } else if (cand['unit_price'] is num &&
                                      (items[idx].unitPrice ?? 0) <= 0) {
                                    items[idx].unitPrice = (cand['unit_price'] as num).toDouble();
                                    _itemPriceControllers[items[idx]]?.text = cand['unit_price'].toString();
                                  }
                                });
                              },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Calculated Total',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
              Text(
                '₹${_liveTotal().toStringAsFixed(2)}',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(widget.draft.status);
    final closed = widget.draft.status == 'executed' ||
        widget.draft.status == 'cancelled' ||
        widget.draft.status == 'expired';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.edit_note_rounded, color: _primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.draft.title,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    Text(
                      '${widget.draft.workflow.replaceAll('_', ' ')} • ${widget.draft.sourceChannel.toUpperCase()}',
                      style: GoogleFonts.inter(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(widget.draft.status),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (widget.draft.isOfflineOnly) ...[
            const SizedBox(height: 8),
            Text(
              'Saved on this device. Reconnect to edit, validate, or execute this draft.',
              style: GoogleFonts.inter(fontSize: 11.5, color: _amber),
            ),
          ],
          if (widget.draft.note != null && widget.draft.note!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.draft.note!,
              style: GoogleFonts.inter(fontSize: 12, color: _muted),
            ),
          ],
          if (widget.draft.validationErrors.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _danger.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widget.draft.validationErrors
                    .map((e) => Text(
                          '• ${e['message'] ?? e['field'] ?? 'Invalid field'}',
                          style: GoogleFonts.inter(fontSize: 12, color: _danger),
                        ))
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final field in widget.draft.fields) _buildField(field),
          if (_items != null) _buildItemsSection(),
          if (widget.draft.steps != null && widget.draft.steps!.isNotEmpty) ...[
            Text(
              'Planned Steps (${widget.draft.steps!.length})',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 6),
            for (final step in widget.draft.steps!)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 10,
                      backgroundColor: _primary.withValues(alpha: 0.14),
                      child: Text(
                        '${step['step_index'] ?? ''}',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (step['title'] ?? step['workflow'] ?? '').toString(),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                    ),
                    Text(
                      (step['status'] ?? '').toString(),
                      style: GoogleFonts.inter(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (!closed) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: widget.isBusy || widget.draft.isOfflineOnly
                      ? null
                      : () => widget.onSave(widget.draft, _values, _serializedItems()),
                  child: const Text('Save Draft'),
                ),
                OutlinedButton(
                  onPressed: widget.isBusy || widget.draft.isOfflineOnly
                      ? null
                      : () => widget.onValidate(widget.draft, _values, _serializedItems()),
                  child: const Text('Validate'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _emerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.isBusy || widget.draft.isOfflineOnly
                      ? null
                      : () => widget.onApproveAndExecute(
                            widget.draft,
                            _values,
                            _serializedItems(),
                          ),
                  child: widget.isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Confirm & Execute'),
                ),
                TextButton(
                  onPressed: widget.isBusy || widget.draft.isOfflineOnly
                      ? null
                      : () => widget.onCancel(widget.draft),
                  style: TextButton.styleFrom(foregroundColor: _danger),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

