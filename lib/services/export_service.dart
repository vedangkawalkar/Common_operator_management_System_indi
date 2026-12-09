import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';
import '../state/cable_store.dart';
import '../utils/formatters.dart';

class OperatorReportData {
  const OperatorReportData({
    required this.generatedAt,
    required this.plans,
    required this.customers,
    required this.payments,
    required this.plansById,
    required this.customersById,
    required this.bestSellers,
    required this.totalRevenue,
    required this.operationalExpenses,
    required this.netProfitLoss,
  });

  final DateTime generatedAt;
  final List<Plan> plans;
  final List<Customer> customers;
  final List<Payment> payments;
  final Map<String, Plan> plansById;
  final Map<String, Customer> customersById;
  final List<PlanPerformance> bestSellers;
  final double totalRevenue;
  final double operationalExpenses;
  final double netProfitLoss;
}

class ExportResult {
  const ExportResult({
    required this.fileName,
    required this.tempFilePath,
    required this.savedByUser,
  });

  final String fileName;
  final String tempFilePath;
  final bool savedByUser;
}

class ExportService {
  static final _fileTimestamp = DateFormat('yyyyMMdd_HHmm');

  static String _statusLabel(Customer c, DateTime now) {
    final parts = <String>[];
    if (c.isOverdue) {
      parts.add('Overdue');
    } else if (c.isOverpaid) {
      parts.add('Overpaid');
    }
    parts.add(c.isExpiredAt(now) ? 'Expired' : 'Active');
    return parts.join(' / ');
  }

  static String _pdfText(String input) => input.replaceAll('₹', 'Rs. ');

  static String _pdfCurrency(double amount) {
    final rounded = amount.roundToDouble();
    final numStr = (amount - rounded).abs() < 0.01
        ? rounded.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return 'Rs. $numStr';
  }

  /// Generates a multi-sheet Excel workbook (.xlsx) containing Summary,
  /// Customers, Plans, and Payments.
  static Uint8List generateExcelBytes(OperatorReportData data) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    excel.rename(defaultSheet, 'Summary');

    final now = data.generatedAt;
    final cashTotal = data.payments
        .where((p) => p.method == PaymentMethod.cash)
        .fold<double>(0.0, (s, p) => s + p.amount);
    final upiTotal = data.payments
        .where((p) => p.method == PaymentMethod.upi)
        .fold<double>(0.0, (s, p) => s + p.amount);
    final overdueCount = data.customers.where((c) => c.isOverdue).length;
    final expiredCount =
        data.customers.where((c) => c.isExpiredAt(now)).length;

    // 1. Summary Sheet
    final summary = excel['Summary'];
    summary.appendRow([
      TextCellValue('COMS Cable Operator Report'),
      TextCellValue(formatDateTime(now)),
    ]);
    summary.appendRow([TextCellValue('Metric'), TextCellValue('Value')]);
    summary.appendRow([
      TextCellValue('Total Revenue'),
      DoubleCellValue(data.totalRevenue),
    ]);
    summary.appendRow([
      TextCellValue('Cash Collections'),
      DoubleCellValue(cashTotal),
    ]);
    summary.appendRow([
      TextCellValue('UPI Collections'),
      DoubleCellValue(upiTotal),
    ]);
    summary.appendRow([
      TextCellValue('Operational Expenses'),
      DoubleCellValue(data.operationalExpenses),
    ]);
    summary.appendRow([
      TextCellValue('Net Profit / Loss'),
      DoubleCellValue(data.netProfitLoss),
    ]);
    summary.appendRow([
      TextCellValue('Total Plans'),
      IntCellValue(data.plans.length),
    ]);
    summary.appendRow([
      TextCellValue('Total Customers'),
      IntCellValue(data.customers.length),
    ]);
    summary.appendRow([
      TextCellValue('Overdue Customers'),
      IntCellValue(overdueCount),
    ]);
    summary.appendRow([
      TextCellValue('Expired Subscriptions'),
      IntCellValue(expiredCount),
    ]);

    // 2. Customers Sheet
    final customersSheet = excel['Customers'];
    customersSheet.appendRow([
      TextCellValue('Name'),
      TextCellValue('Phone / STB ID'),
      TextCellValue('Active Plan'),
      TextCellValue('Plan Start'),
      TextCellValue('Plan End'),
      TextCellValue('Balance Due'),
      TextCellValue('Status'),
    ]);
    for (final c in data.customers) {
      final planName = data.plansById[c.activePlanId]?.name ?? c.activePlanId;
      customersSheet.appendRow([
        TextCellValue(c.name),
        TextCellValue(c.phoneOrStbId),
        TextCellValue(planName),
        TextCellValue(formatDate(c.planStartDate)),
        TextCellValue(formatDate(c.planEndDate)),
        DoubleCellValue(c.balanceDue),
        TextCellValue(_statusLabel(c, now)),
      ]);
    }

    // 3. Plans Sheet
    final plansSheet = excel['Plans'];
    plansSheet.appendRow([
      TextCellValue('Plan Name'),
      TextCellValue('HD Channels'),
      TextCellValue('Non-HD Channels'),
      TextCellValue('Total Channels'),
      TextCellValue('Price'),
      TextCellValue('Cycle (Days)'),
      TextCellValue('Active Subscribers'),
      TextCellValue('Total Revenue'),
    ]);
    for (final perf in data.bestSellers) {
      final p = perf.plan;
      plansSheet.appendRow([
        TextCellValue(p.name),
        IntCellValue(p.hdChannelsCount),
        IntCellValue(p.nonHdChannelsCount),
        IntCellValue(p.totalChannels),
        DoubleCellValue(p.price),
        IntCellValue(p.billingCycleDays),
        IntCellValue(perf.activeSubscribers),
        DoubleCellValue(perf.totalRevenue),
      ]);
    }

    // 4. Payments Sheet
    final paymentsSheet = excel['Payments'];
    paymentsSheet.appendRow([
      TextCellValue('Date & Time'),
      TextCellValue('Customer'),
      TextCellValue('Plan'),
      TextCellValue('Amount'),
      TextCellValue('Method'),
      TextCellValue('Note'),
    ]);
    for (final pay in data.payments) {
      final customerName =
          data.customersById[pay.customerId]?.name ?? pay.customerId;
      final planName = data.plansById[pay.planId]?.name ??
          (pay.planNameSnapshot.isNotEmpty ? pay.planNameSnapshot : pay.planId);
      paymentsSheet.appendRow([
        TextCellValue(formatDateTime(pay.timestamp)),
        TextCellValue(customerName),
        TextCellValue(planName),
        DoubleCellValue(pay.amount),
        TextCellValue(pay.method.label),
        TextCellValue(pay.note),
      ]);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook');
    }
    return Uint8List.fromList(encoded);
  }

  /// Generates a formatted multi-page PDF report containing financial summary,
  /// best-seller plans, customers, and payment history.
  static Future<Uint8List> generatePdfBytes(OperatorReportData data) async {
    final doc = pw.Document();
    final now = data.generatedAt;
    final cashTotal = data.payments
        .where((p) => p.method == PaymentMethod.cash)
        .fold<double>(0.0, (s, p) => s + p.amount);
    final upiTotal = data.payments
        .where((p) => p.method == PaymentMethod.upi)
        .fold<double>(0.0, (s, p) => s + p.amount);
    final overdueCount = data.customers.where((c) => c.isOverdue).length;
    final expiredCount =
        data.customers.where((c) => c.isExpiredAt(now)).length;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'COMS Cable Operator Report',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blue900,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Generated: ${formatDateTime(now)}',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Text(
                'Customers: ${data.customers.length} | Plans: ${data.plans.length}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
          pw.Divider(thickness: 1, color: PdfColors.grey400),
          pw.SizedBox(height: 8),

          pw.Text(
            'Financial Summary',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: const ['Metric', 'Value'],
            data: [
              ['Total Revenue', _pdfCurrency(data.totalRevenue)],
              ['Cash / UPI', '${_pdfCurrency(cashTotal)} / ${_pdfCurrency(upiTotal)}'],
              ['Operational Expenses', _pdfCurrency(data.operationalExpenses)],
              [
                data.netProfitLoss >= 0 ? 'Net Profit' : 'Net Loss',
                _pdfCurrency(data.netProfitLoss.abs()),
              ],
              ['Overdue / Expired', '$overdueCount Overdue, $expiredCount Expired'],
            ],
          ),
          pw.SizedBox(height: 14),

          pw.Text(
            'Plans Overview',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headers: const [
              'Plan',
              'HD / Non-HD',
              'Price',
              'Active Subs',
              'Revenue',
            ],
            data: data.bestSellers.map((perf) {
              final p = perf.plan;
              return [
                _pdfText(p.name),
                '${p.hdChannelsCount} / ${p.nonHdChannelsCount}',
                _pdfCurrency(p.price),
                '${perf.activeSubscribers}',
                _pdfCurrency(perf.totalRevenue),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 14),

          pw.Text(
            'Customers (${data.customers.length})',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: const [
              'Customer',
              'Phone / STB',
              'Plan',
              'End Date',
              'Balance',
              'Status',
            ],
            data: data.customers.map((c) {
              final planName =
                  data.plansById[c.activePlanId]?.name ?? c.activePlanId;
              final balLabel = c.balanceDue > 0.009
                  ? 'Due ${_pdfCurrency(c.balanceDue)}'
                  : c.balanceDue < -0.009
                      ? 'Credit ${_pdfCurrency(c.balanceDue.abs())}'
                      : 'Settled';
              return [
                _pdfText(c.name),
                _pdfText(c.phoneOrStbId),
                _pdfText(planName),
                formatDate(c.planEndDate),
                balLabel,
                _statusLabel(c, now),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 14),

          pw.Text(
            'Payments (${data.payments.length})',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: const ['Date', 'Customer', 'Plan', 'Amount', 'Method', 'Note'],
            data: data.payments.map((pay) {
              final cName =
                  data.customersById[pay.customerId]?.name ?? pay.customerId;
              final pName = data.plansById[pay.planId]?.name ??
                  (pay.planNameSnapshot.isNotEmpty
                      ? pay.planNameSnapshot
                      : pay.planId);
              return [
                formatDate(pay.timestamp),
                _pdfText(cName),
                _pdfText(pName),
                _pdfCurrency(pay.amount),
                pay.method.label,
                _pdfText(pay.note),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<ExportResult> exportAndSave({
    required Uint8List bytes,
    required String baseName,
    required String extension,
    required DateTime timestamp,
  }) async {
    final fileName = '${baseName}_${_fileTimestamp.format(timestamp)}.$extension';
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}${Platform.pathSeparator}$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    Uri? savedUri;
    try {
      final mimeType = extension == 'pdf'
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      savedUri = await FilePicker.saveFile(
        dialogTitle: 'Save $extension report',
        fileName: fileName,
        mimeType: mimeType,
        allowedExtensions: [extension],
        bytes: bytes,
      );
    } catch (_) {
      savedUri = null;
    }

    return ExportResult(
      fileName: fileName,
      tempFilePath: tempFile.path,
      savedByUser: savedUri != null,
    );
  }

  static Future<void> shareExportFile(String filePath, String subject) {
    return SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: subject,
      ),
    );
  }
}
