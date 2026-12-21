import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PrintService {
  static Future<pw.ThemeData> _theme() async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansArabic-Bold.ttf'));
    return pw.ThemeData.withFont(base: regular, bold: bold);
  }

  static pw.Widget _text(String value, {double size = 12, bool bold = false, pw.TextAlign align = pw.TextAlign.right}) => pw.Text(
        value,
        textDirection: pw.TextDirection.rtl,
        textAlign: align,
        style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
      );

  static Future<Uint8List> receipt({required int invoiceId, required String customer, required bool debt, required List<Map<String, Object?>> lines, required int total}) async {
    final document = pw.Document(theme: await _theme());
    document.addPage(pw.Page(
      pageFormat: PdfPageFormat.roll80,
      margin: const pw.EdgeInsets.all(12),
      textDirection: pw.TextDirection.rtl,
      build: (context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          _text('دكّاني', size: 20, bold: true, align: pw.TextAlign.center),
          _text('وصل بيع رقم #$invoiceId', align: pw.TextAlign.center),
          pw.Divider(),
          if (customer.isNotEmpty) _text('الزبون: $customer'),
          _text('الحالة: ${debt ? 'دين غير مسدد' : 'واصل'}'),
          _text('التاريخ: ${_date(DateTime.now())}'),
          pw.SizedBox(height: 8),
          for (final line in lines) ...[
            _text('${line['name']}  × ${line['quantity']}', bold: true),
            _text('${_money((line['price'] as int) * (line['quantity'] as int))} د.ع'),
            pw.SizedBox(height: 4),
          ],
          pw.Divider(),
          _text('المجموع: ${_money(total)} د.ع', size: 15, bold: true),
          pw.SizedBox(height: 10),
          _text('شكراً لتسوقكم', align: pw.TextAlign.center),
        ]),
      ),
    ));
    return document.save();
  }

  static Future<void> printReceipt({required int invoiceId, required String customer, required bool debt, required List<Map<String, Object?>> lines, required int total}) async {
    final bytes = await receipt(invoiceId: invoiceId, customer: customer, debt: debt, lines: lines, total: total);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> printReport({required String from, required String to, required List<Map<String, Object?>> invoices}) async {
    final total = invoices.fold<int>(0, (sum, row) => sum + (row['total'] as int));
    final paid = invoices.fold<int>(0, (sum, row) => sum + ((row['payment_type'] == 'paid' || row['debt_settled'] == 1) ? row['total'] as int : 0));
    final document = pw.Document(theme: await _theme());
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      build: (context) => [
        pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          _text('دكّاني — تقرير مبيعات', size: 20, bold: true),
          _text('الفترة: $from إلى $to'),
          _text('عدد الفواتير: ${invoices.length}'),
          _text('مجموع المبيعات: ${_money(total)} د.ع'),
          _text('واصل: ${_money(paid)} د.ع'),
          _text('دين غير مسدد: ${_money(total - paid)} د.ع'),
          pw.SizedBox(height: 16),
          for (final invoice in invoices)
            pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 5), child: _text('#${invoice['id']}  ${invoice['customer'] ?? '—'}  ${invoice['payment_type'] == 'debt' ? (invoice['debt_settled'] == 1 ? 'دين مسدد' : 'دين غير مسدد') : 'واصل'}  ${_money(invoice['total'] as int)} د.ع')),
        ])),
      ],
    ));
    final Uint8List bytes = await document.save();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static String _money(int value) {
    final raw = value.toString();
    return raw.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  static String _date(DateTime date) => '${date.year.toString().padLeft(4, '0')}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
}
