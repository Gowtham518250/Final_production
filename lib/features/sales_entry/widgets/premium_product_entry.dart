import '../../../widgets/offline_first_text.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../language_provider.dart';
import '../controllers/sales_entry_provider.dart';
import '../models/sales_item.dart';

class PremiumProductEntryList extends StatelessWidget {
  const PremiumProductEntryList({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<SalesEntryProvider>(
      builder: (context, provider, child) {
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: provider.entries.length,
          separatorBuilder: (_, __) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: const Color(0xFFE5E7EB)),
          ),
          itemBuilder: (context, index) {
            final item = provider.entries[index];
            return _ProductEntryCard(
              key: ValueKey('entry_${item.id}'),
              index: index,
              item: item,
              showDelete: provider.entries.length > 1,
              onDelete: () => provider.removeEntry(index),
              onChanged: (updatedItem) =>
                  provider.updateEntry(index, updatedItem),
            );
          },
        );
      },
    );
  }
}

class _ProductEntryCard extends StatefulWidget {
  final int index;
  final SalesItem item;
  final bool showDelete;
  final VoidCallback onDelete;
  final Function(SalesItem) onChanged;

  const _ProductEntryCard({
    Key? key,
    required this.index,
    required this.item,
    required this.showDelete,
    required this.onDelete,
    required this.onChanged,
  }) : super(key: key);

  @override
  State<_ProductEntryCard> createState() => _ProductEntryCardState();
}

class _ProductEntryCardState extends State<_ProductEntryCard> {
  @override
  Widget build(BuildContext context) {
    final selectedLocale = context.watch<LanguageProvider>().locale;
    final item = widget.item;
    final quantityStr = item.quantity % 1 == 0
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(2);
    final priceStr = item.price.toStringAsFixed(2);
    final totalStr = item.subtotal.toStringAsFixed(0);
    final taxStr = item.gst.toStringAsFixed(0);

    return GestureDetector(
      onTap: () => _showEditModal(context, selectedLocale),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Item name and tag
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // "New item" tag for voice-added items
                      if (item.catalogMatched == false) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'New item',
                            style: GoogleFonts.poppins(
                              color: const Color(0xFF047857),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OfflineFirstText(
                          item.itemName,
                          kind: DisplayKind.productName,
                          locale: selectedLocale,
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF1E293B),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Quantity × Rate
                  Text(
                    '$quantityStr × ₹$priceStr',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Total and Tax
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₹$totalStr',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1E293B),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tax ($taxStr%)',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF64748B),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            // Delete button
            if (widget.showDelete)
              GestureDetector(
                onTap: widget.onDelete,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFFEF4444),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showEditModal(BuildContext context, Locale selectedLocale) {
    showDialog(
      context: context,
      builder: (context) => _ItemEditModal(
        item: widget.item,
        onSave: (updated) {
          widget.onChanged(updated);
          Navigator.of(context).pop();
        },
        onDelete: widget.showDelete ? widget.onDelete : null,
        selectedLocale: selectedLocale,
      ),
    );
  }
}

class _ItemEditModal extends StatefulWidget {
  final SalesItem item;
  final Function(SalesItem) onSave;
  final VoidCallback? onDelete;
  final Locale selectedLocale;

  const _ItemEditModal({
    required this.item,
    required this.onSave,
    required this.onDelete,
    required this.selectedLocale,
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
  late FocusNode _nameFocus;
  late FocusNode _qtyFocus;
  late FocusNode _rateFocus;

  String _selectedTax = 'None';
  final List<String> _taxOptions = ['None', '5%', '12%', '18%', '28%'];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.item.itemName);
    _qtyCtrl = TextEditingController(text: widget.item.quantity.toString());
    _unitCtrl = TextEditingController(text: 'kg'); // Default unit
    _rateCtrl = TextEditingController(text: widget.item.price.toString());
    _discPctCtrl = TextEditingController(text: '0');
    _discAmtCtrl = TextEditingController(text: widget.item.discount.toString());
    _nameFocus = FocusNode();
    _qtyFocus = FocusNode();
    _rateFocus = FocusNode();

    // Set initial tax selection
    if (widget.item.gst > 0) {
      _selectedTax = '${widget.item.gst.toInt()}%';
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
  double get _effectiveDiscount => _discountAmt > 0
      ? _discountAmt
      : (_subtotal * _discountPct / 100);
  double get _taxableAmount => (_subtotal - _effectiveDiscount).clamp(0.0, double.infinity);
  double get _taxRate => _selectedTax == 'None'
      ? 0.0
      : double.tryParse(_selectedTax.replaceAll('%', '')) ?? 0.0;
  double get _taxAmount => _taxableAmount * _taxRate / 100;
  double get _total => _taxableAmount + _taxAmount;

  void _save() {
    final updated = widget.item.copyWith(
      itemName: _nameCtrl.text,
      quantity: _quantity,
      price: _rate,
      gst: _taxRate,
      discount: _effectiveDiscount,
    );
    widget.onSave(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
            const SizedBox(height: 16),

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
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF4F46E5)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
              onPressed: () {},
              icon: const Icon(Icons.add, size: 14),
              label: Text(
                '+ Add HSN',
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
            const SizedBox(height: 16),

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
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFF4F46E5)),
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
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFF4F46E5)),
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
            const SizedBox(height: 16),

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
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFF4F46E5)),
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
                          borderRadius: BorderRadius.circular(8),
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
                borderRadius: BorderRadius.circular(8),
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
                  const SizedBox(height: 8),
                  _totalRow('Subtotal (Rate x Qty)', '₹${_subtotal.toStringAsFixed(2)}'),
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
                      const SizedBox(width: 8),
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
                              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _totalRow('Tax %', '$_selectedTax'),
                  _totalRow('Tax Amount', '₹${_taxAmount.toStringAsFixed(2)}'),
                  const SizedBox(height: 8),
                  Container(
                    height: 1,
                    color: const Color(0xFFE5E7EB),
                  ),
                  const SizedBox(height: 8),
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
                        borderRadius: BorderRadius.circular(8),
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
