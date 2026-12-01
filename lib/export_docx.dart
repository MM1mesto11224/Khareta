import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'model.dart';

String _t(N n) => n.mark.isEmpty ? n.text : '${n.mark} ${n.text}';

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// مخطط نصي بمسافات بادئة
String outlineText(N root) {
  final b = StringBuffer();
  void go(N n, int d) {
    b.writeln('${'    ' * d}${d == 0 ? '' : '- '}${_t(n)}');
    for (final k in n.kids) {
      go(k, d + 1);
    }
  }
  go(root, 0);
  return b.toString();
}

/// ملف Word (.docx) من الخريطة: العنوان ثم الفروع كقائمة مسافات، بدون مكتبات Word
Uint8List buildDocx(String title, N root, {Uint8List? png, int w = 0, int h = 0}) {
  final body = StringBuffer();
  void para(String text, int level, {bool bold = false, int size = 24}) {
    body.write('<w:p><w:pPr><w:bidi/><w:ind w:right="${level * 500}"/></w:pPr>'
        '<w:r><w:rPr>${bold ? '<w:b/><w:bCs/>' : ''}<w:rtl/><w:sz w:val="$size"/><w:szCs w:val="$size"/></w:rPr>'
        '<w:t xml:space="preserve">${_x(text)}</w:t></w:r></w:p>');
  }
  para(title, 0, bold: true, size: 36);
  if (png != null && w > 0 && h > 0) {
    // عرض النص في A4 نحو 16 سم؛ أقصى ارتفاع 22 سم (1 سم = 360000 EMU)
    var cx = 16 * 360000, cy = (cx * h / w).round();
    if (cy > 22 * 360000) {
      cy = 22 * 360000;
      cx = (cy * w / h).round();
    }
    body.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:drawing>'
        '<wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="$cx" cy="$cy"/><wp:docPr id="1" name="map"/>'
        '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
        '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:nvPicPr><pic:cNvPr id="0" name="map.png"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="rId1"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>'
        '</a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>'
        '<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
  }
  void go(N n, int d) {
    para(d == 0 ? _t(n) : '• ${_t(n)}', d, bold: d <= 1);
    for (final k in n.kids) {
      go(k, d + 1);
    }
  }
  go(root, 0);

  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final files = {
    '[Content_Types].xml':
        '$head<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/>'
            '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
    '_rels/.rels':
        '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>',
    'word/document.xml':
        '$head<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"><w:body>$body'
            '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/></w:sectPr></w:body></w:document>',
  };
  if (png != null) {
    files['word/_rels/document.xml.rels'] =
        '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/map.png"/></Relationships>';
  }
  final a = Archive();
  files.forEach((name, content) {
    final bytes = utf8.encode(content);
    a.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  if (png != null) a.addFile(ArchiveFile('word/media/map.png', png.length, png));
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}
