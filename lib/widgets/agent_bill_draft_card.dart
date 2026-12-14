import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

typedef AgentBillDraftSubmit = Future<void> Function(
  String customerName,
  String customerPhone,
  List<Map<String, dynamic>> items,
);

class _BillDraftItemEditor {
  _BillDraftItemEditor(Map<String, dynamic> item)
      : name = TextEditingController(text: (item['product_name'] ?? '').toString()),
        quantity = TextEditingController(text: item['quantity']?.toString() ?? ''),
        price = TextEditingController(text: item['unit_price']?.toString() ?? ''),
        unit = item['unit']?.toString();

  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController price;
  final String? unit;

  Map<String, dynamic> toPayload() => {
        'product_name': name.text.trim(),
        'quantity': double.tryParse(quantity.text.trim()),
        'unit_price': double.tryParse(price.text.trim()),
        if (unit != null && unit!.trim().isNotEmpty) 'unit': unit,
      };

  void dispose() {
    name.dispose();
    quantity.dispose();
    price.dispose();
  }
}

class AgentBillDraftCard extends StatefulWidget {
  const AgentBillDraftCard({
    super.key,
    required this.draft,
    required this.isBusy,
    required this.onSubmit,
    required this.onDismiss,
  });

  final Map<String, dynamic> draft;
  final bool isBusy;
  final AgentBillDraftSubmit onSubmit;
  final VoidCallback onDismiss;

  @override
  State<AgentBillDraftCard> createState() => _AgentBillDraftCardState();
}

class _AgentBillDraftCardState extends State<AgentBillDraftCard> {
  static const Color _primary = Color(0xFF4F46E5);
  static const Color _ink = Color(0xFF172554);
  static const Color _muted = Color(0xFF64748B);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _danger = Color(0xFFDC2626);

  late final TextEditingController _customerName;
  late final TextEditingController _customerPhone;
  late List<_BillDraftItemEditor> _items;
  bool _nameEdited = false;
  bool _phoneEdited = false;
  bool _itemsEdited = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _customerName = TextEditingController(
      text: (widget.draft['customer_name'] ?? '').toString(),
    );
    _customerPhone = TextEditingController(
      text: (widget.draft['customer_phone'] ?? '').toString(),
    );
    _items = _parseItems(widget.draft['items']);
  }

  List<_BillDraftItemEditor> _parseItems(dynamic raw) {
    if (raw is List) {
      final parsed = raw.whereType<Map>().map((item) =>
        _BillDraftItemEditor(Map<String, dynamic>.from(item))).toList();
      if (parsed.isNotEmpty) return parsed;
    }
    return [_BillDraftItemEditor(const <String, dynamic>{})];
  }

  @override
  void didUpdateWidget(covariant AgentBillDraftCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.draft, widget.draft)) return;
    if (!_nameEdited) {
      _customerName.text = (widget.draft['customer_name'] ?? '').toString();
    }
    if (!_phoneEdited) {
      _customerPhone.text = (widget.draft['customer_phone'] ?? '').toString();
    }
    if (!_itemsEdited) {
      for (final item in _items) {
        item.dispose();
      }
      _items = _parseItems(widget.draft['items']);
    }
  }

  @override
  void dispose() {
    _customerName.dispose();
    _customerPhone.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    final name = _customerName.text.trim();
    if (name.isEmpty) return 'Customer name is required.';
    if (RegExp(r'\d').hasMatch(name)) {
      return 'Customer name cannot contain numbers.';
    }

    final digits =
        _customerPhone.text.trim().replaceAll(RegExp(r'\D'), '');
    final phone = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : digits;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      return 'Enter a valid 10-digit customer phone number.';
    }

    if (_items.isEmpty) return 'Add at least one bill item.';
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      final itemNumber = (i + 1).toString();
      if (item.name.text.trim().isEmpty) {
        return 'Enter a product name for item ' + itemNumber + '.';
      }
      final quantity = double.tryParse(item.quantity.text.trim());
      if (quantity == null || !quantity.isFinite || quantity <= 0) {
        return 'Enter a valid quantity for item ' + itemNumber + '.';
      }
      final price = double.tryParse(item.price.text.trim());
      if (price == null || !price.isFinite || price <= 0) {
        return 'Enter a valid unit price for item ' + itemNumber + '.';
      }
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() => _error = _validate());
    if (_error != null || widget.isBusy) return;

    final digits =
        _customerPhone.text.trim().replaceAll(RegExp(r'\D'), '');
    final phone = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : digits;
    await widget.onSubmit(
      _customerName.text.trim(),
      phone,
      _items.map((item) => item.toPayload()).toList(),
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(38, 6, 8, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB8B5EE)),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: _primary, size: 23),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Complete the bill',
                  style: GoogleFonts.inter(
                    color: _ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss bill draft',
                onPressed: widget.isBusy ? null : widget.onDismiss,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Text(
            'Review the details we understood and fill any missing details. Nothing is saved until you confirm the preview.',
            style: GoogleFonts.inter(color: _muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _customerName,
            enabled: !widget.isBusy,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Customer name (required)'),
            onChanged: (_) => setState(() {
              _nameEdited = true;
              _error = null;
            }),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _customerPhone,
            enabled: !widget.isBusy,
            keyboardType: TextInputType.phone,
            decoration: _decoration('Customer phone (required)'),
            onChanged: (_) => setState(() {
              _phoneEdited = true;
              _error = null;
            }),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bill items',
                  style: GoogleFonts.inter(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: widget.isBusy
                    ? null
                    : () => setState(() {
                          _itemsEdited = true;
                          _items.add(_BillDraftItemEditor(
                            const <String, dynamic>{},
                          ));
                          _error = null;
                        }),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add item'),
              ),
            ],
          ),
          for (var i = 0; i < _items.length; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: Column(
                children: [
                  TextFormField(
                    controller: _items[i].name,
                    enabled: !widget.isBusy,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration('Product name *'),
                    onChanged: (_) => setState(() {
                      _itemsEdited = true;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _items[i].quantity,
                          enabled: !widget.isBusy,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: _decoration('Quantity *'),
                          onChanged: (_) => setState(() {
                            _itemsEdited = true;
                            _error = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: TextFormField(
                          controller: _items[i].price,
                          enabled: !widget.isBusy,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: _decoration('Unit price *'),
                          onChanged: (_) => setState(() {
                            _itemsEdited = true;
                            _error = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  if (_items.length > 1)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: widget.isBusy
                            ? null
                            : () => setState(() {
                                  _items[i].dispose();
                                  _items.removeAt(i);
                                  _itemsEdited = true;
                                  _error = null;
                                }),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: const Text('Remove item'),
                        style: TextButton.styleFrom(
                          foregroundColor: _danger,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              style: GoogleFonts.inter(
                color: _danger,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: widget.isBusy ? null : _submit,
              icon: widget.isBusy
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.receipt_long_rounded, size: 18),
              label: Text(
                widget.isBusy ? 'Preparing preview…' : 'Create bill preview',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Customer name and phone are mandatory. A valid 10-digit phone is required before the bill preview can be created.',
            style: GoogleFonts.inter(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
