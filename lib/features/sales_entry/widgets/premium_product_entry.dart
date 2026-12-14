import '../../../live_translated_text.dart';
import '../../../widgets/offline_first_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../language_provider.dart';
import '../../../voice_billing_localization.dart';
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
  late TextEditingController _nameCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _gstCtrl;
  late TextEditingController _discCtrl;

  late FocusNode _nameNode;
  late FocusNode _qtyNode;
  late FocusNode _priceNode;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    _nameCtrl = TextEditingController(text: widget.item.itemName);
    _qtyCtrl = TextEditingController(text: widget.item.quantity.toString());
    _priceCtrl = TextEditingController(text: widget.item.price.toString());
    _gstCtrl = TextEditingController(text: widget.item.gst.toString());
    _discCtrl = TextEditingController(text: widget.item.discount.toString());

    _nameNode = FocusNode();
    _qtyNode = FocusNode();
    _priceNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _ProductEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync external changes (e.g., from Voice command or Provider) into text fields
    if (widget.item.itemName != oldWidget.item.itemName &&
        _nameCtrl.text != widget.item.itemName) {
      _nameCtrl.text = widget.item.itemName;
    }
    if (widget.item.quantity != oldWidget.item.quantity &&
        _qtyCtrl.text != widget.item.quantity.toString()) {
      _qtyCtrl.text = widget.item.quantity.toString();
    }
    if (widget.item.price != oldWidget.item.price &&
        _priceCtrl.text != widget.item.price.toString()) {
      _priceCtrl.text = widget.item.price.toString();
    }
    if (widget.item.gst != oldWidget.item.gst &&
        _gstCtrl.text != widget.item.gst.toString()) {
      _gstCtrl.text = widget.item.gst.toString();
    }
    if (widget.item.discount != oldWidget.item.discount &&
        _discCtrl.text != widget.item.discount.toString()) {
      _discCtrl.text = widget.item.discount.toString();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _gstCtrl.dispose();
    _discCtrl.dispose();
    _nameNode.dispose();
    _qtyNode.dispose();
    _priceNode.dispose();
    super.dispose();
  }

  void _notifyChange() {
    final updatedQuantity = double.tryParse(_qtyCtrl.text) ?? 0.0;
    final updatedPrice = double.tryParse(_priceCtrl.text) ?? 0.0;
    final updated = widget.item.copyWith(
      itemName: _nameCtrl.text,
      quantity: updatedQuantity,
      price: updatedPrice,
      gst: double.tryParse(_gstCtrl.text) ?? 0.0,
      discount: double.tryParse(_discCtrl.text) ?? 0.0,
      quantityReviewed: widget.item.quantityNeedsConfirmation &&
              updatedQuantity != widget.item.quantity
          ? true
          : null,
      priceReviewed: widget.item.priceNeedsConfirmation &&
              updatedPrice != widget.item.price
          ? true
          : null,
    );
    widget.onChanged(updated);
  }

  Widget _voiceReviewToggle({
    required bool checked,
    required String label,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      value: checked,
      onChanged: onChanged,
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: LiveTranslatedText(
        label,
        style: GoogleFonts.poppins(
          color: const Color(0xFF475569),
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedLocale = context.watch<LanguageProvider>().locale;
    Widget cardContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(6),
              ),
              child: LiveTranslatedText(
                'ITEM ',
                style: GoogleFonts.spaceMono(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 20,
                    color: Color(0xFF4F46E5),
                  ),
                  onPressed: () {}, // Optional scan logic
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                ),
                if (widget.showDelete)
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Color(0xFFEF4444),
                    ),
                    onPressed: widget.onDelete,
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(4),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Fields Row 1 (Name & Qty)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PremiumProductEntry(
                    controller: _nameCtrl,
                    focusNode: _nameNode,
                    label: VoiceBillingLocalization.label('Product Name', selectedLocale.languageCode),
                    icon: Icons.inventory_2_rounded,
                    onChanged: (_) => _notifyChange(),
                  ),
                  if (widget.item.displayName.trim().isNotEmpty &&
                      widget.item.displayName.trim().toLowerCase() !=
                          widget.item.itemName.trim().toLowerCase())
                    Padding(
                      padding: const EdgeInsets.only(left: 4, top: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            VoiceBillingLocalization.label(
                              'In your selected language:',
                              selectedLocale.languageCode,
                            ),
                            locale: selectedLocale,
                            style: GoogleFonts.poppins(
                              color: const Color(0xFF64748B),
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              widget.item.displayName,
                              locale: widget.item.displayLanguage.isEmpty
                                  ? selectedLocale
                                  : Locale(widget.item.displayLanguage.split('-').first),
                              style: GoogleFonts.poppins(
                                color: const Color(0xFF4F46E5),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_nameCtrl.text.trim().isNotEmpty &&
                      selectedLocale.languageCode.toLowerCase() != 'en')
                    Padding(
                      padding: const EdgeInsets.only(left: 4, top: 3),
                      child: OfflineFirstText(
                        _nameCtrl.text.trim(),
                        kind: DisplayKind.productName,
                        locale: selectedLocale,
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF4F46E5),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: PremiumProductEntry(
                controller: _qtyCtrl,
                focusNode: _qtyNode,
                label: VoiceBillingLocalization.label('Qty', selectedLocale.languageCode),
                icon: Icons.numbers_rounded,
                keyboardType: TextInputType.number,
                onChanged: (_) => _notifyChange(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Fields Row 2 (Price & Disc)
        Row(
          children: [
            Expanded(
              child: PremiumProductEntry(
                controller: _priceCtrl,
                focusNode: _priceNode,
                label: VoiceBillingLocalization.label('Price', selectedLocale.languageCode),
                icon: Icons.currency_rupee_rounded,
                keyboardType: TextInputType.number,
                onChanged: (_) => _notifyChange(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PremiumProductEntry(
                controller: _discCtrl,
                label: VoiceBillingLocalization.label('Disc (₹)', selectedLocale.languageCode),
                icon: Icons.percent_rounded,
                keyboardType: TextInputType.number,
                onChanged: (_) => _notifyChange(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PremiumProductEntry(
                controller: _gstCtrl,
                label: VoiceBillingLocalization.label('GST %', selectedLocale.languageCode),
                icon: Icons.receipt_long_rounded,
                keyboardType: TextInputType.number,
                onChanged: (_) => _notifyChange(),
              ),
            ),
          ],
        ),
        if (widget.item.isVoiceGenerated &&
            (widget.item.identityNeedsConfirmation ||
                widget.item.quantityNeedsConfirmation ||
                widget.item.priceNeedsConfirmation ||
                widget.item.interpretationNeedsConfirmation)) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              border: Border.all(color: const Color(0xFFFDE68A)),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiveTranslatedText(
                  'Review required before saving this voice item',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF92400E),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.item.identityNeedsConfirmation)
                  _voiceReviewToggle(
                    checked: widget.item.identityReviewed,
                    label: 'I verified the product name',
                    onChanged: (value) => context
                        .read<SalesEntryProvider>()
                        .reviewVoiceEvidence(
                          widget.index,
                          productIdentity: value == true,
                        ),
                  ),
                if (widget.item.quantityNeedsConfirmation)
                  _voiceReviewToggle(
                    checked: widget.item.quantityReviewed,
                    label: 'I verified the quantity and unit',
                    onChanged: (value) => context
                        .read<SalesEntryProvider>()
                        .reviewVoiceEvidence(
                          widget.index,
                          quantity: value == true,
                        ),
                  ),
                if (widget.item.priceNeedsConfirmation)
                  _voiceReviewToggle(
                    checked: widget.item.priceReviewed,
                    label: 'I verified the selling price',
                    onChanged: (value) => context
                        .read<SalesEntryProvider>()
                        .reviewVoiceEvidence(
                          widget.index,
                          price: value == true,
                        ),
                  ),
                if (widget.item.interpretationNeedsConfirmation)
                  _voiceReviewToggle(
                    checked: widget.item.interpretationReviewed,
                    label: 'I checked the extracted details',
                    onChanged: (value) => context
                        .read<SalesEntryProvider>()
                        .reviewVoiceEvidence(
                          widget.index,
                          interpretation: value == true,
                        ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),

        // Item Subtotal indicator
        if (widget.item.subtotal > 0)
          Align(
            alignment: Alignment.centerRight,
            child: LiveTranslatedText(
              'Item Total: ₹',
              style: GoogleFonts.spaceMono(
                color: const Color(0xFF10B981),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );

    return cardContent;
  }
}

class PremiumProductEntry extends StatelessWidget {
  const PremiumProductEntry({
    Key? key,
    required this.controller,
    required this.label,
    required this.icon,
    this.focusNode,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.validator,
    this.suffixIcon,
  }) : super(key: key);

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final FocusNode? focusNode;
  final TextInputType keyboardType;
  final Function(String)? onChanged;
  final FormFieldValidator<String>? validator;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        onChanged: onChanged,
        validator: validator,
        style: GoogleFonts.poppins(
          color: const Color(0xFF111827),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.poppins(
            color: const Color(0xFF6B7280),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(icon, size: 16, color: const Color(0xFF9CA3AF)),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          isDense: true,
        ),
      ),
    );
  }
}
