import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'financial_math.dart';
import 'notification_service.dart';

class ExportService {
  static DateTime? parseSalesDate(dynamic rawDate) {
    if (rawDate == null || rawDate.toString().trim().isEmpty) return null;
    if (rawDate is DateTime) return rawDate.toLocal();

    final value = rawDate.toString().trim();
    final trimmed = value.replaceFirst(RegExp(r'\s+Z$'), 'Z');
    final hasClock = RegExp(r'[ T]\d{1,2}:\d{2}').hasMatch(trimmed);
    final hasExplicitZone =
        trimmed.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(trimmed);

    // Match the transaction-history screen: timestamps without an explicit
    // offset are backend UTC timestamps, not device-local wall-clock values.
    if (hasClock) {
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) {
        if (hasExplicitZone) return parsed.toLocal();
        final asUtc = DateTime.tryParse('${trimmed}Z');
        if (asUtc != null) return asUtc.toLocal();
      }
    }

    for (final pattern in [
      'yyyy-MM-dd',
      'yyyy/MM/dd',
      'dd-MM-yyyy',
      'dd/MM/yyyy',
      'MM/dd/yyyy',
      'yyyy-MM-dd HH:mm:ss',
      'yyyy-MM-ddTHH:mm:ss',
      'yyyy-MM-ddTHH:mm:ssZ',
      'yyyy-MM-ddTHH:mm:ss.SSSZ',
    ]) {
      final parsed = _tryParseFormat(trimmed, pattern);
      if (parsed != null) return parsed;
    }

    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso.toLocal();

    final fallback = DateTime.tryParse(trimmed.replaceAll('/', '-'));
    if (fallback != null) return fallback.toLocal();

    return null;
  }

  static DateTime? _tryParseFormat(String value, String format) {
    try {
      final formatter = DateFormat(format);
      final parsed = formatter.parseStrict(value);
      return parsed.toLocal();
    } catch (_) {
      return null;
    }
  }

  static bool _hasRecordedClock(dynamic rawValue) {
    if (rawValue is DateTime) return true;
    final value = rawValue?.toString().trim() ?? '';
    return RegExp(r'\d{1,2}:\d{2}').hasMatch(value);
  }

  static const List<String> _recordedTimestampKeys = [
    'event_timestamp',
    'sale_timestamp',
    'recorded_at',
    'recordedAt',
    'created_at',
    'createdAt',
    'timestamp',
    'paid_at',
    'paidAt',
    'payment_timestamp',
    'updated_at',
    'updatedAt',
    'date',
    'sale_date',
  ];

  static DateTime? resolveSalesDate(Map<String, dynamic>? sale) {
    if (sale == null) return null;

    // Prefer the actual event/creation timestamp over a business-date field.
    // This prevents a date-only "date" value from masking created_at's time.
    for (final key in _recordedTimestampKeys) {
      final rawValue = sale[key];
      if (!_hasRecordedClock(rawValue)) continue;
      final parsed = parseSalesDate(rawValue);
      if (parsed != null) return parsed;
    }

    // Business/invoice dates are a fallback for older records that never
    // stored an event timestamp. They must not be presented as a sale time.
    for (final key in const [
      'date',
      'sale_date',
      'business_date',
      'invoice_date',
      'paid_date',
      'payment_date',
    ]) {
      final parsed = parseSalesDate(sale[key]);
      if (parsed != null) return parsed;
    }

    final raw = sale['raw'];
    if (raw is Map) {
      return resolveSalesDate(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  /// Returns null when the source record contains only a business date.
  static DateTime? resolveSalesEventTime(Map<String, dynamic>? sale) {
    if (sale == null) return null;
    for (final key in _recordedTimestampKeys) {
      final rawValue = sale[key];
      if (!_hasRecordedClock(rawValue)) continue;
      final parsed = parseSalesDate(rawValue);
      if (parsed != null) return parsed;
    }

    final raw = sale['raw'];
    if (raw is Map) {
      return resolveSalesEventTime(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  static String formatSalesDate(DateTime? value) =>
      value == null ? 'N/A' : DateFormat('dd/MM/yyyy').format(value.toLocal());

  static String formatSalesTime(DateTime? value) => value == null
      ? 'Not recorded'
      : DateFormat('hh:mm:ss a').format(value.toLocal());

  static double _exportNumber(dynamic value, [double fallback = 0]) {
    if (value is num) {
      final parsed = value.toDouble();
      return parsed.isFinite ? parsed : fallback;
    }
    final parsed = double.tryParse(value?.toString() ?? '');
    return parsed != null && parsed.isFinite ? parsed : fallback;
  }

  static double totalInvoiceRevenue(List<Map<String, dynamic>> sales) {
    return sales.fold<double>(
      0,
      (sum, sale) => sum + _exportNumber(sale['total_amount'] ?? sale['total']),
    );
  }

  static double totalProductsSold(List<Map<String, dynamic>> sales) {
    return flattenSalesForExport(sales).fold<double>(
      0,
      (sum, line) => sum + _exportNumber(line['quantity'] ?? line['qty'], 1),
    );
  }

  static String formatProductQuantity(double quantity) {
    return quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toString();
  }

  static String _firstExportText(
    Map<String, dynamic> primary,
    Map<String, dynamic>? fallback,
  ) {
    for (final record in [primary, if (fallback != null) fallback]) {
      for (final field in const [
        'product_name',
        'productName',
        'display_name',
        'displayName',
        'product',
        'item',
        'itemName',
        'description',
        'name',
        'title',
      ]) {
        final value = record[field]?.toString().trim() ?? '';
        if (value.isNotEmpty &&
            value.toLowerCase() != 'null' &&
            value.toLowerCase() != 'n/a' &&
            value.toLowerCase() != 'unknown') {
          return value;
        }
      }
    }
    return 'Unspecified item';
  }

  static double _lineExportTotal(Map<String, dynamic> line) {
    for (final field in const [
      'total_with_tax',
      'line_total',
      'total',
      'amount',
    ]) {
      final raw = line[field];
      if (raw == null || raw.toString().trim().isEmpty) continue;
      final parsed = double.tryParse(raw.toString());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    final quantity = _exportNumber(line['quantity'] ?? line['qty'], 1);
    final price = _exportNumber(line['unit_price'] ?? line['price']);
    return CurrencyManager.multiply(price, quantity);
  }

  static double _invoiceExportTotal(Map<String, dynamic> sale) {
    for (final field in const [
      'total_amount',
      'total',
      'total_with_tax',
      'line_total',
      'amount',
    ]) {
      final raw = sale[field];
      if (raw == null || raw.toString().trim().isEmpty) continue;
      final parsed = double.tryParse(raw.toString());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return _lineExportTotal(sale);
  }

  static double? _declaredInvoiceExportTotal(Map<String, dynamic> sale) {
    for (final field in const [
      'total_amount',
      'total',
      'total_with_tax',
      'amount',
    ]) {
      final raw = sale[field];
      if (raw == null || raw.toString().trim().isEmpty) continue;
      final parsed = double.tryParse(raw.toString());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return null;
  }

  /// Converts invoice snapshots into export rows without using invoice totals
  /// as if they were product-line totals. Parent timestamps/payment metadata
  /// are inherited; product, quantity, price and amount come from each line.
  /// The source records are never mutated.
  @visibleForTesting
  static List<Map<String, dynamic>> flattenSalesForExport(
    List<Map<String, dynamic>> sales,
  ) {
    final rows = <Map<String, dynamic>>[];
    for (final sale in sales) {
      final lineItems = sale['line_items'];
      final items = sale['items'];
      final rawLines = lineItems is List && lineItems.isNotEmpty
          ? lineItems
          : items is List
          ? items
          : const <dynamic>[];

      if (rawLines.isEmpty) {
        final row = Map<String, dynamic>.from(sale);
        final name = _firstExportText(row, null);
        final quantity = _exportNumber(row['quantity'] ?? row['qty'], 1);
        final price = _exportNumber(row['unit_price'] ?? row['price']);
        row['product_name'] = name;
        row['product'] = name;
        row['item'] = name;
        row['quantity'] = quantity;
        row['qty'] = quantity;
        row['price'] = price;
        row['unit_price'] = price;
        row['export_total'] = _invoiceExportTotal(row);
        rows.add(row);
        continue;
      }

      for (final rawLine in rawLines) {
        if (rawLine is! Map) continue;
        final line = Map<String, dynamic>.from(rawLine);
        // Line values enrich the parent invoice, but null/blank aliases must
        // not erase the parent timestamp, payment method, customer or invoice ID.
        final row = Map<String, dynamic>.from(sale);
        for (final entry in line.entries) {
          final value = entry.value;
          if (value == null || (value is String && value.trim().isEmpty)) {
            continue;
          }
          row[entry.key] = value;
        }
        final name = _firstExportText(line, sale);
        final quantity = _exportNumber(line['quantity'] ?? line['qty'], 1);
        final price = _exportNumber(
          line['unit_price'] ?? line['price'] ?? line['selling_price'],
        );
        row['product_name'] = name;
        row['product'] = name;
        row['item'] = name;
        row['quantity'] = quantity;
        row['qty'] = quantity;
        row['price'] = price;
        row['unit_price'] = price;
        // Crucial: do not let the parent invoice's total leak into a line
        // when the nested item omits its own amount.
        row['export_total'] = _lineExportTotal(line);
        rows.add(row);
      }

      final invoiceTotal = _declaredInvoiceExportTotal(sale);
      if (invoiceTotal != null) {
        final lineTotal = rawLines.whereType<Map>().fold<double>(
          0,
          (sum, line) =>
              sum + _lineExportTotal(Map<String, dynamic>.from(line)),
        );
        final adjustment = double.parse(
          (invoiceTotal - lineTotal).toStringAsFixed(2),
        );
        if (adjustment.abs() >= 0.01) {
          rows.add({
            ...sale,
            'product_name': 'Invoice Adjustment',
            'product': 'Invoice Adjustment',
            'item': 'Invoice Adjustment',
            'quantity': 0,
            'qty': 0,
            'price': 0,
            'unit_price': 0,
            'export_total': adjustment,
            'is_invoice_adjustment': true,
          });
        }
      }
    }
    return rows;
  }

  /// Generate CSV from sales data
  static Future<String> generateCSV(List<Map<String, dynamic>> sales) async {
    try {
      // Invoice history is stored as one row with nested line_items/items.
      // Export one row per actual product line, not one fake N/A product per bill.
      final sortedSales = flattenSalesForExport(sales);
      sortedSales.sort((a, b) {
        final dateA =
            resolveSalesDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB =
            resolveSalesDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateA.compareTo(dateB);
      });

      List<List<dynamic>> csvData = [
        [
          'Date',
          'Recorded Time',
          'Product',
          'Quantity',
          'Price',
          'Total',
          'Payment Method',
        ],
      ];

      for (var sale in sortedSales) {
        final double price = _exportNumber(sale['unit_price'] ?? sale['price']);
        final double qty = _exportNumber(sale['quantity'] ?? sale['qty'], 1);
        final double total = _exportNumber(sale['export_total']);
        final saleDate = resolveSalesDate(sale);
        final saleEventTime = resolveSalesEventTime(sale);

        csvData.add([
          formatSalesDate(saleDate),
          formatSalesTime(saleEventTime),
          sale['product_name'] ??
              sale['product'] ??
              sale['item'] ??
              'Unspecified item',
          qty,
          'Rs.${price.toStringAsFixed(2)}',
          'Rs.${total.toStringAsFixed(2)}',
          sale['paymentMethod'] ?? sale['payment_method'] ?? 'Cash',
        ]);
      }

      String csv = const ListToCsvConverter().convert(csvData);
      return csv;
    } catch (e) {
      throw Exception('CSV generation failed: $e');
    }
  }

  /// Generate GSTR-1 CSV from sales data
  static Future<String> generateGSTR1CSV(
    List<Map<String, dynamic>> sales,
  ) async {
    try {
      List<List<dynamic>> csvData = [
        [
          'GSTIN/UIN of Recipient',
          'Receiver Name',
          'Invoice Number',
          'Invoice Date',
          'Invoice Value',
          'Place Of Supply',
          'Reverse Charge',
          'Applicable % of Tax Rate',
          'Invoice Type',
          'E-Commerce GSTIN',
          'Rate',
          'Taxable Value',
          'Cess Amount',
        ],
      ];

      for (var sale in sales) {
        final double price =
            double.tryParse(sale['price']?.toString() ?? '0') ?? 0;
        final double qty =
            double.tryParse(
              sale['quantity']?.toString() ?? sale['qty']?.toString() ?? '1',
            ) ??
            1;
        final double gstPercent =
            double.tryParse(sale['gstPercent']?.toString() ?? '18') ?? 18.0;
        final saleDate = resolveSalesDate(sale) ?? DateTime.now();

        final double invoiceValue = CurrencyManager.multiply(price, qty);
        final double taxableValue = invoiceValue / (1 + (gstPercent / 100));

        csvData.add([
          '', // GSTIN of Recipient
          sale['customerName'] ?? 'Walk-in', // Receiver Name
          sale['invoiceId'] ?? 'N/A', // Invoice Number
          _formatDate(saleDate), // Invoice Date
          invoiceValue.toStringAsFixed(2), // Invoice Value
          '', // Place Of Supply
          'N', // Reverse Charge
          '', // Applicable % of Tax Rate
          'Regular B2C', // Invoice Type
          '', // E-Commerce GSTIN
          gstPercent.toStringAsFixed(2), // Rate
          taxableValue.toStringAsFixed(2), // Taxable Value
          '0', // Cess Amount
        ]);
      }

      String csv = const ListToCsvConverter().convert(csvData);
      return csv;
    } catch (e) {
      throw Exception('GSTR-1 CSV generation failed: $e');
    }
  }

  /// Generate Tally Prime Sales Register CSV
  static Future<String> generateTallyCSV(
    List<Map<String, dynamic>> sales,
  ) async {
    try {
      List<List<dynamic>> csvData = [
        [
          'Date',
          'Voucher Type',
          'Voucher Number',
          'Party Name',
          'Sales Ledger',
          'Item Name',
          'Billed Qty',
          'Rate',
          'Amount',
        ],
      ];

      final exportRows = flattenSalesForExport(sales);
      for (var sale in exportRows) {
        final double price = _exportNumber(sale['unit_price'] ?? sale['price']);
        final double qty = _exportNumber(sale['quantity'] ?? sale['qty'], 1);
        final double total = _exportNumber(sale['export_total']);
        final saleDate = resolveSalesDate(sale);

        csvData.add([
          saleDate == null ? formatSalesDate(null) : _formatDate(saleDate),
          'Sales',
          sale['invoice_number'] ??
              sale['invoiceId'] ??
              sale['sale_id'] ??
              'N/A',
          sale['customer_name'] ?? sale['customerName'] ?? 'Walk-in',
          'Local Sales',
          sale['product_name'] ??
              sale['product'] ??
              sale['item'] ??
              'Unspecified item',
          qty.toString(),
          price.toStringAsFixed(2),
          total.toStringAsFixed(2),
        ]);
      }

      String csv = const ListToCsvConverter().convert(csvData);
      return csv;
    } catch (e) {
      throw Exception('Tally CSV generation failed: $e');
    }
  }

  /// Generate Excel from sales data
  static Future<List<int>> generateExcel(
    List<Map<String, dynamic>> sales,
  ) async {
    try {
      final sortedSales = flattenSalesForExport(sales);
      sortedSales.sort((a, b) {
        final dateA =
            resolveSalesDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB =
            resolveSalesDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateA.compareTo(dateB);
      });

      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Sales Report'];
      excel.delete('Sheet1'); // Remove default sheet

      final summarySheet = excel['Summary'];
      summarySheet.appendRow([TextCellValue('Metric'), TextCellValue('Value')]);
      summarySheet.appendRow([
        TextCellValue('Transactions'),
        IntCellValue(sales.length),
      ]);
      summarySheet.appendRow([
        TextCellValue('Products Sold'),
        DoubleCellValue(totalProductsSold(sales)),
      ]);
      summarySheet.appendRow([
        TextCellValue('Total Revenue'),
        DoubleCellValue(totalInvoiceRevenue(sales)),
      ]);

      // Header row
      List<String> headers = [
        'Date',
        'Recorded Time',
        'Product',
        'Quantity',
        'Price',
        'Total',
        'Payment Method',
      ];
      sheetObject.appendRow(headers.map((h) => TextCellValue(h)).toList());

      // Data rows
      for (var sale in sortedSales) {
        final double price = _exportNumber(sale['unit_price'] ?? sale['price']);
        final double qty = _exportNumber(sale['quantity'] ?? sale['qty'], 1);
        final double total = _exportNumber(sale['export_total']);
        final saleDate = resolveSalesDate(sale);
        final saleEventTime = resolveSalesEventTime(sale);

        sheetObject.appendRow([
          TextCellValue(formatSalesDate(saleDate)),
          TextCellValue(formatSalesTime(saleEventTime)),
          TextCellValue(
            sale['product_name'] ??
                sale['product'] ??
                sale['item'] ??
                'Unspecified item',
          ),
          DoubleCellValue(qty),
          TextCellValue('Rs.${price.toStringAsFixed(2)}'),
          TextCellValue('Rs.${total.toStringAsFixed(2)}'),
          TextCellValue(
            sale['paymentMethod'] ?? sale['payment_method'] ?? 'Cash',
          ),
        ]);
      }

      return excel.encode() ?? [];
    } catch (e) {
      debugPrint('Excel export error: $e');
      throw Exception('Excel generation failed: $e');
    }
  }

  static Future<Directory> _getPublicDirectory() async {
    if (!kIsWeb && Platform.isAndroid) {
      Directory dir = Directory('/storage/emulated/0/Download');
      if (!await dir.exists()) {
        dir = Directory('/storage/emulated/0/Downloads');
      }
      if (!await dir.exists()) {
        return await getApplicationDocumentsDirectory();
      }
      return dir;
    }
    return await getApplicationDocumentsDirectory();
  }

  /// Save Excel to file
  static Future<String> saveExcel(List<int> bytes, {String? fileName}) async {
    try {
      final directory = await _getPublicDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      String formattedFileName = fileName ?? 'retail_sales_$timestamp';
      if (!formattedFileName.endsWith('.xlsx')) formattedFileName += '.xlsx';

      final file = File('${directory.path}/$formattedFileName');
      await file.writeAsBytes(bytes);
      await _scanMediaFile(file.path);

      await NotificationService().showDownloadNotification(
        'Excel Export Complete',
        'Saved as $formattedFileName in Downloads',
        file.path,
      );

      return file.path;
    } catch (e) {
      throw Exception('Failed to save Excel: $e');
    }
  }

  /// Save CSV to file
  static Future<String> saveCSV(String csvContent, {String? fileName}) async {
    try {
      final directory = await _getPublicDirectory();
      final timestamp = DateTime.now().toString().replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      String formattedFileName = fileName ?? 'sales_$timestamp';
      if (!formattedFileName.endsWith('.csv')) formattedFileName += '.csv';

      final file = File('${directory.path}/$formattedFileName');

      await file.writeAsString(csvContent);
      await _scanMediaFile(file.path);

      // Show notification
      await NotificationService().showDownloadNotification(
        'Export Complete',
        'Sales CSV saved: $formattedFileName',
        file.path,
      );

      return file.path;
    } catch (e) {
      throw Exception('Failed to save CSV: $e');
    }
  }

  /// Generate PDF from sales data
  static Future<void> generateAndPrintPDF(
    List<Map<String, dynamic>> sales, {
    String? shopName,
    String? shopPhone,
    String? totalRevenue,
    String? dateRange,
  }) async {
    try {
      final sortedSales = flattenSalesForExport(sales);
      sortedSales.sort((a, b) {
        final dateA =
            resolveSalesDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB =
            resolveSalesDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateA.compareTo(dateB);
      });

      debugPrint('📄 Generating PDF for ${sortedSales.length} line items...');
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (context) => [
            // Header
            pw.Header(
              level: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    shopName ?? 'Sales Report',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    'Report Period: ${dateRange ?? 'Custom'}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                  pw.Text(
                    'Generated: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                  if (shopPhone != null)
                    pw.Text(
                      'Contact: $shopPhone',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  pw.SizedBox(height: 20),
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                ],
              ),
            ),
            // Summary
            pw.Container(
              padding: const pw.EdgeInsets.all(15),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 0.5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Summary',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Total Transactions: ${sales.length}'),
                      pw.Text(
                        'Products Sold: ${formatProductQuantity(totalProductsSold(sales))}',
                      ),
                      pw.Text(
                        'Total Revenue: ${totalRevenue ?? 'Rs.0.00'}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            // Table
            pw.Text(
              'Transaction Details',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headers: [
                'Sale Date',
                'Recorded Time',
                'Product',
                'Qty',
                'Price',
                'Total',
                'Method',
              ],
              data: sortedSales.map((sale) {
                final double price = _exportNumber(
                  sale['unit_price'] ?? sale['price'],
                );
                final double qty = _exportNumber(
                  sale['quantity'] ?? sale['qty'],
                  1,
                );
                final double total = _exportNumber(sale['export_total']);
                final String name =
                    (sale['product_name'] ??
                            sale['product'] ??
                            sale['item'] ??
                            'Unspecified item')
                        .toString();
                final String dateStr = formatSalesDate(resolveSalesDate(sale));
                final String timeStr = formatSalesTime(
                  resolveSalesEventTime(sale),
                );

                return [
                  dateStr,
                  timeStr,
                  name,
                  qty.toString(),
                  price.toStringAsFixed(0),
                  total.toStringAsFixed(0),
                  sale['paymentMethod'] ?? sale['payment_method'] ?? 'Cash',
                ];
              }).toList(),
              border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              rowDecoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.grey300),
                ),
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Divider(),
            pw.Text(
              'Retail Mind Intelligence – Automated Sales Report',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      );

      // Print or save
      await Printing.layoutPdf(onLayout: (format) async => pdf.save());
    } catch (e) {
      debugPrint('PDF print error: $e');
      throw Exception('PDF generation failed: $e');
    }
  }

  /// Generate PDF and save to file
  static Future<String> savePDF(
    List<Map<String, dynamic>> sales, {
    String? shopName,
    String? shopPhone,
    String? totalRevenue,
    String? dateRange,
  }) async {
    try {
      final sortedSales = flattenSalesForExport(sales);
      sortedSales.sort((a, b) {
        final dateA =
            resolveSalesDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB =
            resolveSalesDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateA.compareTo(dateB);
      });

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    shopName ?? 'Sales Report',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    'Report Period: ${dateRange ?? 'Custom'}',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                  pw.Text(
                    'Generated: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                ],
              ),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(15),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Summary',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Total Transactions: ${sales.length}'),
                      pw.Text(
                        'Total Revenue: ${totalRevenue ?? 'Rs.0.00'}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Transaction Details',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headers: [
                'Sale Date',
                'Recorded Time',
                'Product',
                'Qty',
                'Price',
                'Total',
                'Method',
              ],
              data: sortedSales.map((sale) {
                final double price = _exportNumber(
                  sale['unit_price'] ?? sale['price'],
                );
                final double qty = _exportNumber(
                  sale['quantity'] ?? sale['qty'],
                  1,
                );
                final double total = _exportNumber(sale['export_total']);
                final String name =
                    (sale['product_name'] ??
                            sale['product'] ??
                            sale['item'] ??
                            'Unspecified item')
                        .toString();
                final String dateStr = formatSalesDate(resolveSalesDate(sale));
                final String timeStr = formatSalesTime(
                  resolveSalesEventTime(sale),
                );

                return [
                  dateStr,
                  timeStr,
                  name,
                  qty.toString(),
                  price.toStringAsFixed(0),
                  total.toStringAsFixed(0),
                  sale['paymentMethod'] ?? sale['payment_method'] ?? 'Cash',
                ];
              }).toList(),
              border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
            ),
          ],
        ),
      );

      final directory = await _getPublicDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final file = File('${directory.path}/report_$timestamp.pdf');

      await file.writeAsBytes(await pdf.save());
      await _scanMediaFile(file.path);

      // Show notification
      await NotificationService().showDownloadNotification(
        'PDF Report Generated',
        'Saved as report_$timestamp.pdf in Downloads',
        file.path,
      );

      return file.path;
    } catch (e) {
      debugPrint('PDF save error: $e');
      throw Exception('Failed to save PDF: $e');
    }
  }

  /// Trigger Android MediaScanner to make file visible in file manager
  static Future<void> _scanMediaFile(String filePath) async {
    try {
      if (!kIsWeb && Platform.isAndroid) {
        // Create a dummy read on the file to flush OS cache
        final f = File(filePath);
        await f.length();
      }
    } catch (_) {}
  }

  /// Open the exported file via Android share sheet (shows Open / Share options)
  static Future<void> openWithShareSheet(String filePath) async {
    try {
      final xFile = XFile(filePath);
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          text: 'Retail Mind – Sales Export',
          subject: 'Sales Data Export',
        ),
      );
    } catch (e) {
      throw Exception('Failed to open file: $e');
    }
  }

  static String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    if (date is DateTime) {
      return DateFormat('dd/MM/yyyy HH:mm').format(date.toLocal());
    }

    String str = date.toString().trim();
    if (str.isEmpty || str == 'null') return 'N/A';

    try {
      // Attempt direct parse (handles ISO8601 like 2026-04-03T...)
      DateTime? dt = DateTime.tryParse(str);

      // Fallback for non-ISO formats often found in manual entries
      if (dt == null && str.contains('-')) {
        // If it's something like "2026-04-03" (10 chars), try suffixing
        if (str.length == 10) str = '${str}T12:00:00';
        dt = DateTime.tryParse(str);
      }

      if (dt != null) {
        return DateFormat('dd/MM/yyyy').format(dt.toLocal());
      }
    } catch (_) {}

    return str.length > 10 ? str.substring(0, 10) : str;
  }
}
