import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class FinanceDocumentPdfBuilder {
  static final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static Future<Uint8List> build({
    required String companyName,
    required String documentType,
    required String documentNumber,
    required String partyName,
    required String partyGstin,
    required String description,
    required String placeOfSupply,
    required DateTime issueDate,
    required double taxableValue,
    required double gstRate,
    required double cgst,
    required double sgst,
    required double igst,
    required double total,
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Text(
            companyName,
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                documentType.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text('No: $documentNumber'),
            ],
          ),
          pw.Divider(),
          pw.SizedBox(height: 10),
          pw.Text('Billed to / Supplier: $partyName'),
          if (partyGstin.isNotEmpty) pw.Text('GSTIN: $partyGstin'),
          pw.Text('Place of supply: $placeOfSupply'),
          pw.Text('Date: ${DateFormat('dd MMM yyyy').format(issueDate)}'),
          pw.SizedBox(height: 24),
          pw.TableHelper.fromTextArray(
            headers: const ['Description', 'Taxable value', 'GST rate'],
            data: [
              [
                description,
                _currency.format(taxableValue),
                '${gstRate.toStringAsFixed(2)}%',
              ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellPadding: const pw.EdgeInsets.all(8),
          ),
          pw.SizedBox(height: 16),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 240,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  if (igst > 0) _amountRow('IGST', igst),
                  if (cgst > 0) _amountRow('CGST', cgst),
                  if (sgst > 0) _amountRow('SGST', sgst),
                  pw.Divider(),
                  _amountRow('Total', total, bold: true),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 40),
          pw.Text(
            'Generated from the company finance workspace. Verify tax details '
            'and statutory requirements before issuing or filing.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return pdf.save();
  }

  static pw.Widget _amountRow(String label, double amount,
      {bool bold = false}) {
    final style = pw.TextStyle(
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(_currency.format(amount), style: style),
        ],
      ),
    );
  }
}
