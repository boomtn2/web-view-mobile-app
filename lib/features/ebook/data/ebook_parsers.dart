/// Đọc chữ từ các định dạng ebook bằng Dart thuần (chạy được trong isolate):
/// TXT, EPUB, DOCX và DOC (Word 97–2003). PDF xem `pdf_text.dart`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/ebook_text.dart';

/// Định dạng app nhận, theo phần mở rộng.
enum EbookFormat {
  txt,
  epub,
  docx,
  doc,
  pdf;

  static const extensions = ['txt', 'epub', 'docx', 'doc', 'pdf'];

  static EbookFormat? fromName(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0) return null;
    final ext = fileName.substring(dot + 1).toLowerCase();
    return EbookFormat.values.where((f) => f.name == ext).firstOrNull;
  }
}

/// Tên chương mặc định (đã dịch theo ngôn ngữ app) truyền vào parser.
class ChapterNames {
  const ChapterNames({this.part = 'Phần', this.preface = 'Mở đầu'});

  final String part;
  final String preface;
}

String _stem(String fileName) {
  final base = fileName.split(RegExp(r'[\\/]')).last;
  final dot = base.lastIndexOf('.');
  return (dot > 0 ? base.substring(0, dot) : base).replaceAll('_', ' ').trim();
}

/// File chữ thuần.
ParsedEbook parseTxt(Uint8List bytes, String fileName, {ChapterNames names = const ChapterNames()}) {
  final text = decodeText(bytes);
  // File có dòng trống giữa các đoạn: mỗi dòng là một đoạn. File ngắt dòng
  // cứng (không có dòng trống, dòng dài đều) thì ghép lại.
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  final blank = lines.where((l) => l.trim().isEmpty).length;
  final paragraphs = blank * 4 < lines.length && _looksWrapped(lines)
      ? joinWrappedLines(lines)
      : linesToParagraphs(text);
  return ParsedEbook(
    title: _stem(fileName),
    chapters: splitChapters(paragraphs, fallbackTitle: names.part, preface: names.preface),
  );
}

/// Phần lớn các dòng dài gần bằng nhau: văn bản đã bị ngắt dòng theo độ rộng.
bool _looksWrapped(List<String> lines) {
  final lens = [
    for (final l in lines)
      if (l.trim().length > 20) l.trim().length,
  ]..sort();
  if (lens.length < 20) return false;
  final p75 = lens[(lens.length * 0.75).floor()];
  final near = lens.where((n) => n >= p75 * 0.9 && n <= p75 * 1.1).length;
  return near > lens.length * 0.4 && p75 < 120;
}

// --- EPUB --------------------------------------------------------------------

String? _attr(String tag, String name) {
  final m = RegExp('\\b$name\\s*=\\s*("([^"]*)"|\'([^\']*)\')', caseSensitive: false).firstMatch(tag);
  return m == null ? null : m.group(2) ?? m.group(3);
}

String _text(ArchiveFile f) => decodeText(f.content);

String _dir(String path) => path.contains('/') ? path.substring(0, path.lastIndexOf('/') + 1) : '';

/// Ghép đường dẫn tương đối trong EPUB (có `..`, mã %xx), bỏ `#fragment`.
String _resolve(String base, String href) {
  final clean = Uri.decodeFull(href.split('#').first);
  final parts = <String>[];
  for (final seg in '${_dir(base)}$clean'.split('/')) {
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (seg.isNotEmpty && seg != '.') {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

String? _xmlTag(String xml, String tag) {
  final m = RegExp('<(?:[a-z]+:)?$tag\\b[^>]*>([\\s\\S]*?)</(?:[a-z]+:)?$tag>', caseSensitive: false).firstMatch(xml);
  if (m == null) return null;
  final t = cleanParagraph(decodeEntities(m.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '')));
  return t.isEmpty ? null : t;
}

ParsedEbook parseEpub(Uint8List bytes, String fileName, {ChapterNames names = const ChapterNames()}) {
  final zip = ZipDecoder().decodeBytes(bytes);
  ArchiveFile? find(String path) =>
      zip.findFile(path) ?? zip.files.where((f) => f.name.toLowerCase() == path.toLowerCase()).firstOrNull;

  final container = find('META-INF/container.xml');
  final opfPath = container == null
      ? zip.files.where((f) => f.name.toLowerCase().endsWith('.opf')).firstOrNull?.name
      : RegExp(r'full-path\s*=\s*"([^"]+)"').firstMatch(_text(container))?.group(1);
  final opfFile = opfPath == null ? null : find(opfPath);
  if (opfPath == null || opfFile == null) throw const FormatException('EPUB thiếu file OPF');
  final opf = _text(opfFile);

  final manifest = <String, ({String href, String type, String props})>{};
  for (final m in RegExp(r'<(?:[a-z]+:)?item\b[^>]*>', caseSensitive: false).allMatches(opf)) {
    final tag = m.group(0)!;
    final id = _attr(tag, 'id');
    final href = _attr(tag, 'href');
    if (id == null || href == null) continue;
    manifest[id] = (
      href: _resolve(opfPath, href),
      type: _attr(tag, 'media-type') ?? '',
      props: _attr(tag, 'properties') ?? '',
    );
  }
  final spine = [
    for (final m in RegExp(r'<(?:[a-z]+:)?itemref\b[^>]*>', caseSensitive: false).allMatches(opf))
      if (_attr(m.group(0)!, 'idref') case final id? when manifest.containsKey(id)) manifest[id]!.href,
  ];

  // Mục lục: tên chương theo file (EPUB 3 nav hoặc EPUB 2 NCX).
  final tocTitles = <String, String>{};
  final nav = manifest.values.where((i) => i.props.contains('nav')).firstOrNull;
  final ncxPath =
      manifest.values.where((i) => i.type == 'application/x-dtbncx+xml').firstOrNull?.href ??
      manifest.values.where((i) => i.href.toLowerCase().endsWith('.ncx')).firstOrNull?.href;
  if (nav != null && find(nav.href) != null) {
    final html = _text(find(nav.href)!);
    final toc =
        RegExp(r'<nav\b[^>]*toc[^>]*>([\s\S]*?)</nav>', caseSensitive: false).firstMatch(html)?.group(1) ?? html;
    for (final a in RegExp(r'<a\b([^>]*)>([\s\S]*?)</a>', caseSensitive: false).allMatches(toc)) {
      final href = _attr(a.group(1)!, 'href');
      final label = cleanParagraph(decodeEntities(a.group(2)!.replaceAll(RegExp(r'<[^>]+>'), ' ')));
      if (href != null && label.isNotEmpty) tocTitles.putIfAbsent(_resolve(nav.href, href), () => label);
    }
  } else if (ncxPath != null && find(ncxPath) != null) {
    final ncx = _text(find(ncxPath)!);
    for (final p in RegExp(r'<navPoint\b[\s\S]*?<text>([\s\S]*?)</text>[\s\S]*?<content\b([^>]*)>').allMatches(ncx)) {
      final src = _attr(p.group(2)!, 'src');
      final label = cleanParagraph(decodeEntities(p.group(1)!));
      if (src != null && label.isNotEmpty) tocTitles.putIfAbsent(_resolve(ncxPath, src), () => label);
    }
  }

  final chapters = <EbookChapter>[];
  for (final path in spine) {
    final f = find(path);
    if (f == null) continue;
    final html = _text(f);
    final paragraphs = htmlToParagraphs(html);
    if (paragraphs.fold(0, (n, p) => n + p.length) < 20) continue; // bìa, trang trống
    final title = tocTitles[path] ?? htmlHeading(html) ?? '${names.part} ${chapters.length + 1}';
    if (paragraphs.isNotEmpty && cleanParagraph(paragraphs.first) == title) paragraphs.removeAt(0);
    if (paragraphs.isEmpty) continue;
    // Cả cuốn dồn trong một file: chia tiếp theo tiêu đề trong chữ.
    final size = paragraphs.fold(0, (n, p) => n + p.length);
    if (size > 36000) {
      final parts = splitChapters(paragraphs, fallbackTitle: title, preface: title);
      chapters.addAll(parts);
    } else {
      chapters.add(EbookChapter(title, paragraphs));
    }
  }
  return ParsedEbook(
    title: _xmlTag(opf, 'title') ?? _stem(fileName),
    author: _xmlTag(opf, 'creator') ?? '',
    chapters: chapters,
  );
}

// --- DOCX --------------------------------------------------------------------

ParsedEbook parseDocx(Uint8List bytes, String fileName, {ChapterNames names = const ChapterNames()}) {
  final zip = ZipDecoder().decodeBytes(bytes);
  final doc = zip.findFile('word/document.xml');
  if (doc == null) throw const FormatException('DOCX thiếu word/document.xml');
  final xml = utf8.decode(doc.content, allowMalformed: true);

  final paragraphs = <String>[];
  final headings = <int>{};
  final headingStyle = RegExp(r'^(heading|title|tieude|tiêuđề|u\d|\d)', caseSensitive: false);
  for (final m in RegExp(r'<w:p[ >][\s\S]*?</w:p>').allMatches(xml)) {
    final p = m.group(0)!;
    final buf = StringBuffer();
    for (final r in RegExp(r'<w:t(?:\s[^>]*)?>([\s\S]*?)</w:t>|<w:(tab|br|cr)\b[^>]*/>').allMatches(p)) {
      buf.write(r.group(1) != null ? decodeEntities(r.group(1)!) : ' ');
    }
    final text = cleanParagraph(buf.toString());
    if (text.isEmpty) continue;
    final style = RegExp(r'<w:pStyle w:val="([^"]+)"').firstMatch(p)?.group(1) ?? '';
    final outline = p.contains('<w:outlineLvl');
    if ((headingStyle.hasMatch(style) || outline) && text.length <= 120) headings.add(paragraphs.length);
    paragraphs.add(text);
  }

  final core = zip.findFile('docProps/core.xml');
  final meta = core == null ? '' : utf8.decode(core.content, allowMalformed: true);
  return ParsedEbook(
    title: _xmlTag(meta, 'title') ?? _stem(fileName),
    author: _xmlTag(meta, 'creator') ?? '',
    chapters: splitChapters(paragraphs, headings: headings, fallbackTitle: names.part, preface: names.preface),
  );
}

// --- DOC (Word 97–2003) ------------------------------------------------------

/// Đọc chữ từ file .doc: mở Compound File (OLE2), lấy luồng WordDocument và
/// bảng 0Table/1Table, rồi ghép văn bản theo bảng mảnh (piece table).
ParsedEbook parseDoc(Uint8List bytes, String fileName, {ChapterNames names = const ChapterNames()}) {
  final cfb = _Cfb(bytes);
  final word = cfb.stream('WordDocument');
  if (word == null) throw const FormatException('Không phải file Word (.doc)');
  final wd = ByteData.sublistView(word);
  if (wd.getUint16(0, Endian.little) != 0xA5EC) throw const FormatException('File .doc không hợp lệ');
  final flags = wd.getUint16(0x0A, Endian.little);
  if (flags & 0x0100 != 0) throw const FormatException('File .doc được đặt mật khẩu');
  final table = cfb.stream(flags & 0x0200 != 0 ? '1Table' : '0Table');
  if (table == null) throw const FormatException('File .doc thiếu bảng dữ liệu');

  // FIB: vị trí fcClx/lcbClx trong FibRgFcLcb (cặp thứ 33).
  var pos = 32;
  final csw = wd.getUint16(pos, Endian.little);
  pos += 2 + csw * 2;
  final cslw = wd.getUint16(pos, Endian.little);
  pos += 2 + cslw * 4 + 2;
  final fcClx = wd.getUint32(pos + 33 * 8, Endian.little);
  final lcbClx = wd.getUint32(pos + 33 * 8 + 4, Endian.little);
  final td = ByteData.sublistView(table);
  if (fcClx + lcbClx > table.length || lcbClx == 0) throw const FormatException('File .doc không đọc được');

  // Clx: bỏ các Prc (0x01), tới Pcdt (0x02).
  var p = fcClx;
  while (p < fcClx + lcbClx && table[p] == 0x01) {
    p += 3 + td.getUint16(p + 1, Endian.little);
  }
  if (table[p] != 0x02) throw const FormatException('File .doc không đọc được');
  final lcb = td.getUint32(p + 1, Endian.little);
  final plc = p + 5;
  final n = (lcb - 4) ~/ 12;
  final text = StringBuffer();
  for (var i = 0; i < n; i++) {
    final cpStart = td.getUint32(plc + i * 4, Endian.little);
    final cpEnd = td.getUint32(plc + (i + 1) * 4, Endian.little);
    final pcd = plc + (n + 1) * 4 + i * 8;
    final fcRaw = td.getUint32(pcd + 2, Endian.little);
    final compressed = fcRaw & 0x40000000 != 0;
    final len = cpEnd - cpStart;
    if (compressed) {
      final fc = (fcRaw & 0x3FFFFFFF) ~/ 2;
      if (fc + len > word.length) continue;
      text.write(_cp1252(word.sublist(fc, fc + len)));
    } else {
      final fc = fcRaw & 0x3FFFFFFF;
      if (fc + len * 2 > word.length) continue;
      final units = ByteData.sublistView(word, fc, fc + len * 2);
      text.write(String.fromCharCodes([for (var k = 0; k < len; k++) units.getUint16(k * 2, Endian.little)]));
    }
  }

  final paragraphs = linesToParagraphs(_cleanWordText(text.toString()));
  return ParsedEbook(
    title: _stem(fileName),
    chapters: splitChapters(paragraphs, fallbackTitle: names.part, preface: names.preface),
  );
}

/// Bỏ mã trường (giữa 0x13 và 0x14), ký tự điều khiển; ngắt đoạn ở \r, \x0B, \x0C, \x07.
String _cleanWordText(String s) {
  final out = StringBuffer();
  var depth = 0; // > 0: đang ở phần lệnh của trường
  final stack = <bool>[];
  for (final c in s.codeUnits) {
    switch (c) {
      case 0x13:
        stack.add(true);
        depth++;
      case 0x14:
        if (stack.isNotEmpty && stack.last) {
          stack[stack.length - 1] = false;
          depth--;
        }
      case 0x15:
        if (stack.isNotEmpty && stack.removeLast()) depth--;
      default:
        if (depth > 0) continue;
        if (c == 0x0D || c == 0x0B || c == 0x0C || c == 0x07) {
          out.write('\n');
        } else if (c == 0x09) {
          out.write(' ');
        } else if (c >= 0x20 || c == 0x0A) {
          out.writeCharCode(c);
        }
    }
  }
  return out.toString();
}

const _cp1252High = [
  0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x8D, //
  0x017D, 0x8F, 0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, //
  0x0153, 0x9D, 0x017E, 0x0178,
];

String _cp1252(Uint8List b) =>
    String.fromCharCodes([for (final x in b) x >= 0x80 && x < 0xA0 ? _cp1252High[x - 0x80] : x]);

/// Đọc tối thiểu định dạng Compound File Binary (OLE2) để lấy một luồng.
class _Cfb {
  _Cfb(this.data) : _d = ByteData.sublistView(data) {
    if (data.length < 512 || _d.getUint32(0, Endian.little) != 0xE011CFD0) {
      throw const FormatException('Không phải file Word (.doc)');
    }
    _sector = 1 << _d.getUint16(0x1E, Endian.little);
    _mini = 1 << _d.getUint16(0x20, Endian.little);
    _cutoff = _d.getUint32(0x38, Endian.little);

    // DIFAT → danh sách sector của FAT.
    final fatSectors = <int>[];
    for (var i = 0; i < 109; i++) {
      final s = _d.getUint32(0x4C + i * 4, Endian.little);
      if (s < 0xFFFFFFFA) fatSectors.add(s);
    }
    var difat = _d.getUint32(0x44, Endian.little);
    var guard = 0;
    while (difat < 0xFFFFFFFA && guard++ < 10000) {
      final off = _offset(difat);
      final per = _sector ~/ 4 - 1;
      for (var i = 0; i < per; i++) {
        final s = _d.getUint32(off + i * 4, Endian.little);
        if (s < 0xFFFFFFFA) fatSectors.add(s);
      }
      difat = _d.getUint32(off + per * 4, Endian.little);
    }
    for (final s in fatSectors) {
      final off = _offset(s);
      for (var i = 0; i < _sector ~/ 4 && off + i * 4 + 4 <= data.length; i++) {
        _fat.add(_d.getUint32(off + i * 4, Endian.little));
      }
    }

    final dir = _chain(_d.getUint32(0x30, Endian.little));
    for (var o = 0; o + 128 <= dir.length; o += 128) {
      final e = ByteData.sublistView(dir, o, o + 128);
      final nameLen = e.getUint16(0x40, Endian.little);
      if (nameLen < 2) continue;
      final name = String.fromCharCodes([for (var k = 0; k < nameLen ~/ 2 - 1; k++) e.getUint16(k * 2, Endian.little)]);
      _entries.add((
        name: name,
        type: e.getUint8(0x42),
        start: e.getUint32(0x74, Endian.little),
        size: e.getUint32(0x78, Endian.little),
      ));
    }
    final root = _entries.where((e) => e.type == 5).firstOrNull;
    if (root != null) {
      _miniStream = _chain(root.start, root.size);
      final miniFatStart = _d.getUint32(0x3C, Endian.little);
      final mf = miniFatStart >= 0xFFFFFFFA ? Uint8List(0) : _chain(miniFatStart);
      final md = ByteData.sublistView(mf);
      for (var i = 0; i + 4 <= mf.length; i += 4) {
        _miniFat.add(md.getUint32(i, Endian.little));
      }
    }
  }

  final Uint8List data;
  final ByteData _d;
  late final int _sector;
  late final int _mini;
  late final int _cutoff;
  final _fat = <int>[];
  final _miniFat = <int>[];
  Uint8List _miniStream = Uint8List(0);
  final _entries = <({String name, int type, int start, int size})>[];

  int _offset(int sector) => (sector + 1) * _sector;

  Uint8List _chain(int start, [int? size]) {
    final out = BytesBuilder(copy: false);
    var s = start;
    var guard = 0;
    while (s < 0xFFFFFFFA && guard++ < 1 << 20) {
      final off = _offset(s);
      if (off >= data.length) break;
      out.add(Uint8List.sublistView(data, off, (off + _sector).clamp(0, data.length)));
      if (s >= _fat.length) break;
      s = _fat[s];
    }
    final b = out.takeBytes();
    return size != null && size < b.length ? Uint8List.sublistView(b, 0, size) : b;
  }

  Uint8List _miniChain(int start, int size) {
    final out = BytesBuilder(copy: false);
    var s = start;
    var guard = 0;
    while (s < 0xFFFFFFFA && s < _miniFat.length && guard++ < 1 << 20) {
      final off = s * _mini;
      if (off + _mini > _miniStream.length) break;
      out.add(Uint8List.sublistView(_miniStream, off, off + _mini));
      s = _miniFat[s];
    }
    final b = out.takeBytes();
    return size < b.length ? Uint8List.sublistView(b, 0, size) : b;
  }

  Uint8List? stream(String name) {
    final e = _entries.where((e) => e.type == 2 && e.name == name).firstOrNull;
    if (e == null) return null;
    return e.size < _cutoff ? _miniChain(e.start, e.size) : _chain(e.start, e.size);
  }
}
