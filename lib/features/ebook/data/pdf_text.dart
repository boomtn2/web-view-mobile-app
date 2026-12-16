import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:read_pdf_text/read_pdf_text.dart';

import '../domain/ebook_text.dart';
import 'ebook_parsers.dart';

/// Lấy chữ từ PDF (PDFBox trên Android, PDFKit trên iOS), ghép các dòng bị
/// ngắt thành đoạn rồi chia chương. PDF chỉ có ảnh scan thì không có chữ: báo lỗi.
Future<ParsedEbook> parsePdf(Uint8List bytes, String fileName, {ChapterNames names = const ChapterNames()}) async {
  final dir = await getTemporaryDirectory();
  final tmp = File('${dir.path}${Platform.pathSeparator}import-${DateTime.now().microsecondsSinceEpoch}.pdf');
  await tmp.writeAsBytes(bytes, flush: true);
  try {
    final pages = await ReadPdfText.getPDFtextPaginated(tmp.path);
    return parsePdfPages(pages, fileName, names: names);
  } finally {
    try {
      await tmp.delete();
    } catch (_) {}
  }
}

/// Phần xử lý chữ của [parsePdf] (tách riêng để test): [pages] là chữ từng trang.
ParsedEbook parsePdfPages(List<String> pages, String fileName, {ChapterNames names = const ChapterNames()}) {
  final lines = <String>[];
  for (final page in pages) {
    final pageLines = page.split(RegExp(r'\r\n|\r|\n'));
    // Bỏ số trang đứng riêng một dòng ở đầu / cuối trang.
    while (pageLines.isNotEmpty && _isPageNumber(pageLines.last)) {
      pageLines.removeLast();
    }
    while (pageLines.isNotEmpty && _isPageNumber(pageLines.first)) {
      pageLines.removeAt(0);
    }
    lines.addAll(pageLines);
  }
  final paragraphs = joinWrappedLines(lines);
  if (paragraphs.fold(0, (n, p) => n + p.length) < 50) {
    throw const FormatException('PDF không có chữ (có thể là ảnh scan)');
  }
  final dot = fileName.lastIndexOf('.');
  return ParsedEbook(
    title: (dot > 0 ? fileName.substring(0, dot) : fileName).replaceAll('_', ' ').trim(),
    chapters: splitChapters(paragraphs, fallbackTitle: names.part, preface: names.preface),
  );
}

bool _isPageNumber(String line) => RegExp(r'^\s*(?:-\s*)?\d{1,4}(?:\s*-)?\s*$|^\s*$').hasMatch(line);
