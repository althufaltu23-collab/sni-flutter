import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'fee_calc.dart';

/// Builds the fee receipt as a real PDF the parent can save, print or send.
/// Everything on it comes from the student's own record, so the amount and the
/// receipt number always match what the office sees.
class ReceiptPdf {
  static Future<Uint8List> build({
    required Map<String, dynamic> student,
    required Map<String, dynamic> payment,
    required String instituteName,
    required String upi,
  }) async {
    final doc = pw.Document();
    final amt = (payment['amt'] as num?)?.toDouble() ?? 0;
    final paid = FeeCalc.paid(student);
    final due = FeeCalc.due(student);

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Column(children: [
              pw.Text(instituteName,
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text('Fee Receipt',
                  style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
            ]),
          ),
          pw.SizedBox(height: 14),
          pw.Divider(),
          pw.SizedBox(height: 8),
          _row('Receipt no', '${payment['rc'] ?? ''}'),
          _row('Date', '${payment['date'] ?? ''}'),
          _row('Student', '${student['name'] ?? ''}'),
          _row('Student ID', '${student['id'] ?? ''}'),
          _row('Class', '${student['cls'] ?? ''}'),
          _row('Mode', '${payment['mode'] ?? 'UPI'}'),
          _row('Status', '${payment['status'] ?? 'paid'}'),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('Amount received',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.Text('Rs ${amt.toStringAsFixed(0)}',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          ]),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          _row('Total paid till date', 'Rs ${paid.toStringAsFixed(0)}'),
          _row('Balance due', 'Rs ${due.toStringAsFixed(0)}'),
          pw.SizedBox(height: 18),
          pw.Text('This is a computer generated receipt.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          if (upi.isNotEmpty)
            pw.Text('UPI: $upi',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ],
      ),
    ));
    return doc.save();
  }

  static pw.Widget _row(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(v, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ]),
      );

  /// The monthly report: attendance, fees and marks on one page.
  static Future<Uint8List> buildReport({
    required Map<String, dynamic> student,
    required List marks,
    required int present,
    required int totalDays,
    required String instituteName,
  }) async {
    final doc = pw.Document();
    final paid = FeeCalc.paid(student);
    final due = FeeCalc.due(student);
    final pct = totalDays == 0 ? 0 : ((present * 100) / totalDays).round();

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Column(children: [
              pw.Text(instituteName,
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text('Student Report',
                  style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
            ]),
          ),
          pw.SizedBox(height: 14),
          pw.Divider(),
          _row('Student', '${student['name'] ?? ''}'),
          _row('Student ID', '${student['id'] ?? ''}'),
          _row('Class', '${student['cls'] ?? ''}'),
          _row('Report date', DateTime.now().toIso8601String().substring(0, 10)),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text('Attendance',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _row('Present', '$present of $totalDays days'),
          _row('Attendance rate', '$pct%'),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text('Fees',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _row('Paid till date', 'Rs ${paid.toStringAsFixed(0)}'),
          _row('Balance due', 'Rs ${due.toStringAsFixed(0)}'),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text('Marks',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          if (marks.isEmpty)
            pw.Text('No marks recorded yet.',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))
          else
            pw.TableHelper.fromTextArray(
              headers: ['Test', 'Subject', 'Score', 'Date'],
              data: marks.whereType<Map>().map((m) => [
                    '${m['test'] ?? ''}',
                    '${m['subj'] ?? ''}',
                    '${m['score'] ?? ''}/${m['max'] ?? 100}',
                    '${m['date'] ?? ''}',
                  ]).toList(),
              headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 9),
            ),
          pw.SizedBox(height: 16),
          pw.Text('This is a computer generated report.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ],
      ),
    ));
    return doc.save();
  }

  /// Opens the system print / save-as-PDF sheet.
  static Future<void> saveAndShare(Uint8List bytes, String name) =>
      Printing.sharePdf(bytes: bytes, filename: name);
}
