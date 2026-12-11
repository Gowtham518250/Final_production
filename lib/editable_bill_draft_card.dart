import 'package:flutter/material.dart';

/// Editable form shown when the assistant understood only part of a bill.
///
/// Missing required fields are highlighted; the owner fills them in and taps
/// "Save & preview". Nothing is saved to the ledger here: the server
/// re-validates the values and returns the normal confirmable preview.
class EditableBillDraftCard extends StatefulWidget {
  final Map<String, dynamic> draft;
  final Future<void> Function(Map<String, dynamic> fields) onSave;
  final VoidCallback onDismiss;

  const EditableBillDraftCard({
    super.key,
    required this.draft,
    required this.onSave,
    required this.onDismiss,
  });

  @override
  State<EditableBillDraftCard> createState() => _EditableBillDraftCardState();
}

class _ItemControllers {
  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController price;
  final String? unit;
  final Set<String> flagged;

  _ItemControllers({
    required String name,
    required String quantity,
    required String price,
    required this.unit,
    required this.flagged,
  })  : name = TextEditingController(text: name),
        quantity = TextEditingController(text: quantity),
        price = TextEditingController(text: price);

  void dispose() {
    name.dispose();
    quantity.dispose();
    price.dispose();
  }
}

class _EditableBillDraftCardState extends State<EditableBillDraftCard> {
  late final TextEditingController _customerName;
  late final TextEditingController _customerPhone;
  final List<_ItemControllers> _items = [];
  final Set<String> _flaggedTop = {};
  bool _showErrors = false;
  bool _saving = false;
  String? _serverError;

  static final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');

  @override
  void initState() {
    super.initState();
    _customerName = TextEditingController(
      text: widget.draft['customer_name']?.toString() ?? '',
    );
    _customerPhone = TextEditingController(
      text: widget.draft['customer_phone']?.toString() ?? '',
    );
    final missing = widget.draft['missing_fields'];
    if (missing is List) {
      _flaggedTop.addAll(missing.map((e) => e.toString()));
    }
    final rows = widget.draft['items'];
    if (rows is List) {
      for (final raw in rows.whereType<Map>()) {
        _items.add(_controllersFromRow(Map<String, dynamic>.from(raw)));
      }
    }
    if (_items.isEmpty) _items.add(_blankRow());
    // Highlight from the start so the owner sees what is still needed.
    _showErrors = _flaggedTop.isNotEmpty;
  }

  _ItemControllers _controllersFromRow(Map<String, dynamic> row) {
    String fmt(dynamic v) {
      if (v == null) return '';
      final n = num.tryParse(v.toString());
      if (n == null) return v.toString();
      return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
    }

    final missing = row['missing'];
    return _ItemControllers(
      name: row['product_name']?.toString() ?? '',
      quantity: fmt(row['quantity']),
      price: fmt(row['unit_price']),
      unit: row['unit']?.toString(),
      flagged: missing is List ? missing.map((e) => e.toString()).toSet() : {},
    );
  }

  _ItemControllers _blankRow() => _ItemControllers(
        name: '',
        quantity: '',
        price: '',
        unit: null,
        flagged: {'product_name', 'quantity', 'unit_price'},
      );

  @override
  void dispose() {
    _customerName.dispose();
    _customerPhone.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', ''));

  String? _nameError(TextEditingController c) {
    if (!_showErrors) return null;
    return c.text.trim().isEmpty ? 'Required' : null;
  }

  String? _positiveError(TextEditingController c) {
    if (!_showErrors) return null;
    final v = _num(c);
    return (v == null || v <= 0) ? 'Required' : null;
  }

  String? _phoneError() {
    final text = _customerPhone.text.trim();
    if (text.isEmpty) return null;
    return _phonePattern.hasMatch(text) ? null : 'Enter a valid 10-digit number';
  }

  String? _customerNameError() {
    if (!_showErrors) return null;
    final needsName = _customerPhone.text.trim().isNotEmpty &&
        _customerName.text.trim().isEmpty &&
        _flaggedTop.contains('customer_name');
    return needsName ? 'Required for this phone number' : null;
  }

  bool get _isValid {
    if (_phoneError() != null) return false;
    for (final item in _items) {
      final q = _num(item.quantity);
      final p = _num(item.price);
      if (item.name.text.trim().isEmpty) return false;
      if (q == null || q <= 0) return false;
      if (p == null || p <= 0) return false;
    }
    return true;
  }

  double get _total {
    var sum = 0.0;
    for (final item in _items) {
      final q = _num(item.quantity);
      final p = _num(item.price);
      if (q != null && p != null && q > 0 && p > 0) sum += q * p;
    }
    return sum;
  }

  Future<void> _save() async {
    setState(() {
      _showErrors = true;
      _serverError = null;
    });
    if (!_isValid) return;
    setState(() => _saving = true);
    try {
      await widget.onSave({
        'customer_name': _customerName.text.trim(),
        'customer_phone': _customerPhone.text.trim(),
        'items': [
          for (final item in _items)
            {
              'product_name': item.name.text.trim(),
              'quantity': _num(item.quantity),
              'unit': item.unit,
              'unit_price': _num(item.price),
            },
        ],
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label, {String? error, String? prefix}) {
    return InputDecoration(
      labelText: label,
      errorText: error,
      prefixText: prefix,
      isDense: true,
      border: const OutlineInputBorder(),
    );
  }

  Widget _itemRow(int index) {
    final item = _items[index];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: item.name,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration(
                    'Item ${index + 1}',
                    error: _nameError(item.name),
                  ),
                ),
              ),
              if (_items.length > 1)
                IconButton(
                  tooltip: 'Remove item',
                  icon: const Icon(Icons.close),
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                            _items.removeAt(index).dispose();
                          }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: item.quantity,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration(
                    item.unit == null || item.unit!.isEmpty
                        ? 'Quantity'
                        : 'Quantity (${item.unit})',
                    error: _positiveError(item.quantity),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: item.price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration(
                    'Price each',
                    error: _positiveError(item.price),
                    prefix: '₹ ',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.edit_note),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Complete the bill',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dismiss',
                    icon: const Icon(Icons.close),
                    onPressed: _saving ? null : widget.onDismiss,
                  ),
                ],
              ),
              const Text(
                'Fill the highlighted fields. Nothing is saved until you '
                'confirm the preview.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customerName,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                decoration: _decoration(
                  'Customer name (optional)',
                  error: _customerNameError(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _customerPhone,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                onChanged: (_) => setState(() {}),
                decoration: _decoration(
                  'Customer phone (optional)',
                  error: _phoneError(),
                ).copyWith(counterText: ''),
              ),
              for (var i = 0; i < _items.length; i++) _itemRow(i),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saving || _items.length >= 30
                      ? null
                      : () => setState(() => _items.add(_blankRow())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '₹${_total.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (_serverError != null) ...[
                const SizedBox(height: 8),
                Text(_serverError!, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save & preview'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
