/// Xử lý chữ chung cho ebook nhập từ file: giải mã, tách đoạn, chia chương,
/// đoán ngôn ngữ. Hàm thuần, không đụng tới file, để test được.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

/// Một chương sau khi tách: tiêu đề và các đoạn văn.
class EbookChapter {
  const EbookChapter(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

/// Kết quả đọc một file ebook.
class ParsedEbook {
  const ParsedEbook({required this.title, required this.chapters, this.author = ''});

  final String title;
  final String author;
  final List<EbookChapter> chapters;

  int get characters => chapters.fold(0, (n, c) => n + c.paragraphs.fold(0, (m, p) => m + p.length));
}

/// Giải mã file chữ: UTF-8 (có/không BOM), UTF-16 (có BOM), hoặc GBK/GB18030
/// (file truyện tiếng Trung cũ) khi không phải UTF-8 hợp lệ.
String decodeText(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) return _utf16(bytes.sublist(2), little: true);
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) return _utf16(bytes.sublist(2), little: false);
  try {
    return utf8.decode(bytes);
  } on FormatException {
    try {
      return gbk.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes);
    }
  }
}

String _utf16(Uint8List b, {required bool little}) {
  final units = <int>[
    for (var i = 0; i + 1 < b.length; i += 2) little ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1],
  ];
  return String.fromCharCodes(units);
}

final _spaces = RegExp(r'[ \t 　​﻿]+');

/// Chuẩn hoá một đoạn: gộp khoảng trắng, bỏ khoảng trắng đầu/cuối.
String cleanParagraph(String s) => s.replaceAll(_spaces, ' ').trim();

/// Tách văn bản thành đoạn theo dòng; bỏ dòng trống.
List<String> linesToParagraphs(String text) => [
  for (final line in text.split(RegExp(r'\r\n|\r|\n')))
    if (cleanParagraph(line) case final p when p.isNotEmpty) p,
];

final _cjk = RegExp(r'[㐀-鿿豈-﫿]');

bool _isCjk(String ch) => _cjk.hasMatch(ch);

/// Ghép các dòng bị ngắt cứng (PDF) thành đoạn. Dòng kết thúc đoạn khi: dòng
/// sau trống, hoặc dòng này ngắn hơn hẳn các dòng khác và kết thúc bằng dấu câu,
/// hoặc dòng sau trông như tiêu đề chương.
List<String> joinWrappedLines(List<String> lines) {
  final trimmed = [for (final l in lines) cleanParagraph(l)];
  final lengths = [
    for (final l in trimmed)
      if (l.length > 10) l.length,
  ]..sort();
  final typical = lengths.isEmpty ? 0 : lengths[(lengths.length * 0.75).floor().clamp(0, lengths.length - 1)];
  final out = <String>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isNotEmpty) out.add(buf.toString());
    buf.clear();
  }

  for (var i = 0; i < trimmed.length; i++) {
    final line = trimmed[i];
    if (line.isEmpty) {
      flush();
      continue;
    }
    if (isChapterHeading(line)) {
      flush();
      out.add(line);
      continue;
    }
    if (buf.isNotEmpty) {
      final prev = buf.toString();
      final glue = _isCjk(prev[prev.length - 1]) || _isCjk(line[0]) || prev.endsWith('-') ? '' : ' ';
      if (prev.endsWith('-') && !_isCjk(line[0])) {
        buf
          ..clear()
          ..write(prev.substring(0, prev.length - 1));
      }
      buf.write(glue);
    }
    buf.write(line);
    final short = typical == 0 || line.length < typical * 0.8;
    if (short && RegExp(r'[.!?…:;。！？：；”"」』）)]$').hasMatch(line)) flush();
  }
  flush();
  return out;
}

final _heading = RegExp(
  r'^(?:'
  r'(?:chương|chuong|hồi|quyển|phần|tập|chapter|part|book|volume|prologue|epilogue|mở đầu|phần mở đầu|lời mở đầu|vĩ thanh|ngoại truyện|phiên ngoại)'
  r'(?:\s+[\divxlcdmIVXLCDM]+|\s*$|\s*[:.\-–—])'
  r'|第\s*[0-9零〇一二两三四五六七八九十百千万]+\s*[章回节卷集部篇]'
  r'|(?:序章|楔子|序言|尾声|番外|后记)'
  r')',
  caseSensitive: false,
);

/// Dòng trông như tiêu đề chương ("Chương 12: …", "Chapter 3", "第十二章 …").
bool isChapterHeading(String line) {
  final s = line.trim();
  if (s.isEmpty || s.length > 80) return false;
  return _heading.hasMatch(s);
}

/// Chia đoạn thành chương theo các dòng tiêu đề ([headings]: chỉ số các đoạn là
/// tiêu đề, vd. kiểu Heading trong DOCX; không có thì tự nhận theo chữ).
/// Không tìm thấy tiêu đề (hoặc quá ít) thì chia đều thành phần khoảng
/// [chunkChars] ký tự. Chương quá dài (> 3×[chunkChars]) cũng được chia nhỏ
/// để đọc / dịch / nghe nhẹ nhàng.
List<EbookChapter> splitChapters(
  List<String> paragraphs, {
  Set<int>? headings,
  String fallbackTitle = 'Phần',
  String preface = 'Mở đầu',
  int chunkChars = 12000,
}) {
  final useMarks = headings != null && headings.length >= 2;
  bool heading(int i) => useMarks ? headings.contains(i) : isChapterHeading(paragraphs[i]);

  final chapters = <EbookChapter>[];
  String? title;
  var body = <String>[];
  var count = 0;
  for (var i = 0; i < paragraphs.length; i++) {
    final p = paragraphs[i];
    if (!heading(i)) {
      body.add(p);
      continue;
    }
    count++;
    if (body.isEmpty) {
      // Tiêu đề liền tiêu đề (vd. "Quyển 1" rồi "Chương 1"): gộp lại.
      title = title == null ? p : '$title · $p';
      continue;
    }
    chapters.add(EbookChapter(title ?? preface, body));
    body = [];
    title = p;
  }
  if (body.isNotEmpty) chapters.add(EbookChapter(title ?? preface, body));

  if (count < 2) return chunkParagraphs(paragraphs, fallbackTitle, chunkChars);
  return [
    for (final c in chapters)
      if (_size(c.paragraphs) > chunkChars * 3) ...chunkParagraphs(c.paragraphs, c.title, chunkChars) else c,
  ];
}

int _size(List<String> ps) => ps.fold(0, (n, p) => n + p.length);

/// Chia đều các đoạn thành phần khoảng [chunkChars] ký tự, tên "[title] n".
List<EbookChapter> chunkParagraphs(List<String> paragraphs, String title, int chunkChars) {
  final out = <EbookChapter>[];
  var cur = <String>[];
  var size = 0;
  for (final p in paragraphs) {
    if (cur.isNotEmpty && size + p.length > chunkChars) {
      out.add(EbookChapter('$title ${out.length + 1}', cur));
      cur = [];
      size = 0;
    }
    cur.add(p);
    size += p.length;
  }
  if (cur.isNotEmpty) out.add(EbookChapter('$title ${out.length + 1}', cur));
  if (out.length == 1) return [EbookChapter(title, out.single.paragraphs)];
  return out;
}

/// Đoán ngôn ngữ để chọn yêu cầu dịch: 'zh' (nhiều chữ Hán), 'vi' (có dấu
/// tiếng Việt), còn lại 'en' (ngoại ngữ khác, dịch sang tiếng Việt).
String detectLanguage(Iterable<String> paragraphs) {
  var cjk = 0, vi = 0, letters = 0;
  final viRe = RegExp(r'[ăâđêôơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]', caseSensitive: false);
  var seen = 0;
  for (final p in paragraphs) {
    for (final r in p.runes) {
      final ch = String.fromCharCode(r);
      if (_isCjk(ch)) {
        cjk++;
      } else if (viRe.hasMatch(ch)) {
        vi++;
        letters++;
      } else if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
        letters++;
      }
    }
    if (++seen > 400) break;
  }
  if (cjk > letters) return 'zh';
  if (letters > 0 && vi / letters > 0.03) return 'vi';
  return 'en';
}

final _blockTags = RegExp(
  r'<\s*(?:/?(?:p|div|h[1-6]|li|tr|blockquote|section|article|pre|dd|dt|table|ul|ol)\b[^>]*|br\s*/?)>',
  caseSensitive: false,
);

/// HTML/XHTML (chương EPUB) → các đoạn văn.
List<String> htmlToParagraphs(String html) {
  var s = html;
  s = s.replaceAll(RegExp(r'<head\b[\s\S]*?</head>', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'<(script|style)\b[\s\S]*?</\1>', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
  s = s.replaceAll(_blockTags, '\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  return linesToParagraphs(decodeEntities(s));
}

/// Tiêu đề đầu tiên (h1–h3 hoặc title) trong một trang HTML.
String? htmlHeading(String html) {
  for (final re in [
    RegExp(r'<h[1-3]\b[^>]*>([\s\S]*?)</h[1-3]>', caseSensitive: false),
    RegExp(r'<title\b[^>]*>([\s\S]*?)</title>', caseSensitive: false),
  ]) {
    final m = re.firstMatch(html);
    if (m == null) continue;
    final t = cleanParagraph(decodeEntities(m.group(1)!.replaceAll(RegExp(r'<[^>]+>'), ' ')));
    if (t.isNotEmpty) return t;
  }
  return null;
}

const _entities = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' ', 'hellip': '…'};

String decodeEntities(String s) => s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
  final e = m.group(1)!;
  if (e.startsWith('#x') || e.startsWith('#X')) {
    return String.fromCharCode(int.tryParse(e.substring(2), radix: 16) ?? 0x3F);
  }
  if (e.startsWith('#')) return String.fromCharCode(int.tryParse(e.substring(1)) ?? 0x3F);
  return _entities[e.toLowerCase()] ?? m.group(0)!;
});
