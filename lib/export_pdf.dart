import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// PDF من صورة الخريطة (صفحة واحدة A4، اتجاهها حسب شكل الخريطة).
/// الخريطة مضمّنة كصورة، فلا تظهر مشاكل خطوط عربية، لكن النص غير قابل للتحديد.
Future<Uint8List> buildPdf(Uint8List png, int w, int h) async {
  final doc = pw.Document();
  doc.addPage(pw.Page(
    pageFormat: w > h ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(24),
    build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)),
  ));
  return doc.save();
}
