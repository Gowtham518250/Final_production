import 'package:flutter/material.dart';

import '../../../live_translated_text.dart';
import '../../../local_storage_service.dart';
import '../../../sales_dedup_helper.dart';
import '../../../widgets/rm/rm_components.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key});

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  List<Map<String, dynamic>> _bills = [];
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final localInvoices = await LocalStorageService.loadLocalInvoices();
      final sales = await LocalStorageService.loadSales();
      final bills = SalesDedupHelper.dedupeBills([...localInvoices, ...sales]);
      if (!mounted) return;
      setState(() {
        _bills = bills;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  double _amount(Map<String, dynamic> bill) {
    for (final key in const [
      'total_amount',
      'grand_total',
      'invoice_total',
      'total',
      'amount',
    ]) {
      final value = bill[key];
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  double _paidAmount(Map<String, dynamic> bill) {
    for (final key in const ['paid_amount', 'amount_paid', 'paid']) {
      final value = bill[key];
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  String _status(Map<String, dynamic> bill) {
    final total = _amount(bill);
    final paid = _paidAmount(bill);
    if (paid >= total && total > 0) return 'Paid';
    if (paid > 0) return 'Partially paid';
    final method =
        (bill['payment_method'] ?? bill['paymentMode'] ?? bill['method'] ?? '')
            .toString()
            .toLowerCase();
    if (method.contains('udhaar') || method.contains('credit')) {
      return 'Udhaar';
    }
    return 'Unpaid';
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'All') return _bills;
    if (_filter == 'Udhaar') {
      return _bills.where((bill) => _status(bill) == 'Udhaar').toList();
    }
    if (_filter == 'Paid') {
      return _bills.where((bill) => _status(bill) == 'Paid').toList();
    }
    return _bills
        .where(
          (bill) =>
              _status(bill) == 'Unpaid' || _status(bill) == 'Partially paid',
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) => RmScaffold(
    appBar: const RmAppBar(title: 'Bills'),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: RmSegmentedControl<String>(
                  values: const [
                    ('All', 'All'),
                    ('Paid', 'Paid'),
                    ('Unpaid', 'Unpaid'),
                    ('Udhaar', 'Udhaar'),
                  ],
                  selected: _filter,
                  onSelected: (value) => setState(() => _filter = value),
                ),
              ),
              Expanded(
                child: _filtered.isEmpty
                    ? const RmEmptyState(message: 'No bills match this filter.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: _filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final bill = _filtered[index];
                          final status = _status(bill);
                          final number =
                              (bill['invoice_number'] ??
                                      bill['invoice_id'] ??
                                      bill['sale_id'] ??
                                      bill['id'] ??
                                      'Bill')
                                  .toString();
                          final customer =
                              (bill['customer_name'] ??
                                      bill['customerName'] ??
                                      bill['customer'] ??
                                      'Walk-in customer')
                                  .toString();
                          final type = status == 'Paid'
                              ? RmStatusType.paid
                              : status == 'Udhaar'
                              ? RmStatusType.udhaar
                              : status == 'Partially paid'
                              ? RmStatusType.partiallyPaid
                              : RmStatusType.unpaid;
                          return RmCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      LiveTranslatedText(
                                        number,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      LiveTranslatedText(
                                        customer,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    RmAmount(_amount(bill)),
                                    const SizedBox(height: 6),
                                    RmStatusBadge(label: status, type: type),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
  );
}
