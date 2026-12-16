import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/ebook/data/ebook_parsers.dart';
import 'package:webview/features/ebook/data/pdf_text.dart';
import 'package:webview/features/ebook/domain/ebook_text.dart';
import 'package:webview/features/source/domain/novel_source.dart';
import 'package:webview/features/source/domain/plugin.dart';

Uint8List _zip(Map<String, String> files) {
  final a = Archive();
  files.forEach((name, text) => a.addFile(ArchiveFile.bytes(name, utf8.encode(text))));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  group('TXT', () {
    test('chia chương theo tiêu đề', () {
      const text = 'Lời giới thiệu.\n\nChương 1: Khởi đầu\nĐoạn một.\nĐoạn hai.\n\nChương 2 Gặp gỡ\nĐoạn ba.\n';
      final b = parseTxt(Uint8List.fromList(utf8.encode(text)), 'Truyen_hay.txt');
      expect(b.title, 'Truyen hay');
      expect(b.chapters.map((c) => c.title), ['Mở đầu', 'Chương 1: Khởi đầu', 'Chương 2 Gặp gỡ']);
      expect(b.chapters[1].paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    });

    test('file GBK tiếng Trung', () {
      const text = '第一章 开始\n他走了过去。\n第二章 结束\n她笑了。\n';
      final b = parseTxt(Uint8List.fromList(gbk.encode(text)), 'a.txt');
      expect(b.chapters.map((c) => c.title), ['第一章 开始', '第二章 结束']);
      expect(detectLanguage(b.chapters.expand((c) => c.paragraphs)), 'zh');
    });

    test('không có tiêu đề: chia đều thành phần', () {
      final paras = [for (var i = 0; i < 300; i++) 'Đoạn văn số $i ' * 10];
      final chapters = splitChapters(paras, chunkChars: 12000);
      expect(chapters.length, greaterThan(1));
      expect(chapters.first.title, 'Phần 1');
      expect(chapters.expand((c) => c.paragraphs).length, 300);
    });

    test('tiêu đề liền nhau được gộp', () {
      final c = splitChapters(['Quyển 1', 'Chương 1', 'a', 'Chương 2', 'b']);
      expect(c.map((e) => e.title), ['Quyển 1 · Chương 1', 'Chương 2']);
    });
  });

  test('ghép dòng bị ngắt cứng (PDF)', () {
    final b = parsePdfPages([
      'Chapter 1\nThe quick brown fox jumps over the lazy dog and keeps\nrunning far away into the night.\n1',
      'Another paragraph starts here and it is long enough to\nwrap onto the next line of the page.\nChapter 2\nShort end.',
    ], 'book.pdf');
    expect(b.chapters.map((c) => c.title), ['Chapter 1', 'Chapter 2']);
    expect(
      b.chapters.first.paragraphs.first,
      'The quick brown fox jumps over the lazy dog and keeps running far away into the night.',
    );
    expect(detectLanguage(b.chapters.expand((c) => c.paragraphs)), 'en');
  });

  test('EPUB: thứ tự spine, tên chương từ mục lục', () {
    final bytes = _zip({
      'META-INF/container.xml':
          '<container><rootfiles><rootfile full-path="OEBPS/content.opf"/></rootfiles></container>',
      'OEBPS/content.opf':
          '''<package><metadata><dc:title>Sách Thử</dc:title><dc:creator>Tác Giả</dc:creator></metadata>
<manifest>
<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
<item id="c2" href="text/c%202.xhtml" media-type="application/xhtml+xml"/>
<item id="c1" href="text/c1.xhtml" media-type="application/xhtml+xml"/>
<item id="cover" href="cover.xhtml" media-type="application/xhtml+xml"/>
</manifest>
<spine><itemref idref="cover"/><itemref idref="c1"/><itemref idref="c2"/></spine></package>''',
      'OEBPS/nav.xhtml': '<html><body><nav epub:type="toc"><ol><li><a href="text/c1.xhtml">Một</a></li><li><a href="text/c%202.xhtml#x">Hai</a></li></ol></nav></body></html>',
      'OEBPS/cover.xhtml': '<html><body><img src="c.jpg"/></body></html>',
      'OEBPS/text/c1.xhtml': '<html><head><title>x</title></head><body><h1>Một</h1><p>Xin chào &amp; tạm biệt.</p><p>Dòng<br/>mới</p></body></html>',
      'OEBPS/text/c 2.xhtml': '<html><body><p>Chương hai có nội dung đủ dài.</p></body></html>',
    });
    final b = parseEpub(bytes, 'x.epub');
    expect(b.title, 'Sách Thử');
    expect(b.author, 'Tác Giả');
    expect(b.chapters.map((c) => c.title), ['Một', 'Hai']);
    expect(b.chapters.first.paragraphs, ['Xin chào & tạm biệt.', 'Dòng', 'mới']);
  });

  test('DOCX: kiểu Heading thành chương', () {
    String p(String text, [String? style]) =>
        '<w:p>${style == null ? '' : '<w:pPr><w:pStyle w:val="$style"/></w:pPr>'}<w:r><w:t xml:space="preserve">$text</w:t></w:r></w:p>';
    final bytes = _zip({
      'word/document.xml':
          '<w:document><w:body>${p('Lời nói đầu')}${p('Khởi hành', 'Heading1')}${p('Nội dung một')}'
          '${p('Trở về', 'Heading1')}${p('Nội dung &lt;hai&gt;')}</w:body></w:document>',
      'docProps/core.xml': '<cp:coreProperties><dc:title>Hành Trình</dc:title></cp:coreProperties>',
    });
    final b = parseDocx(bytes, 'h.docx');
    expect(b.title, 'Hành Trình');
    expect(b.chapters.map((c) => c.title), ['Mở đầu', 'Khởi hành', 'Trở về']);
    expect(b.chapters.last.paragraphs, ['Nội dung <hai>']);
  });

  test('DOC (Word 97)', () {
    final b = parseDoc(File('test/fixtures/simple.doc').readAsBytesSync(), 'simple.doc');
    expect(b.chapters.single.paragraphs, ['This is a simple file created with Word 97-SR2.']);
  });

  test('đoán ngôn ngữ', () {
    expect(detectLanguage(['Hắn bước tới, mỉm cười nói với nàng.']), 'vi');
    expect(detectLanguage(['He walked to the door and smiled at her.']), 'en');
  });

  test('nhận dạng link WikiCV', () {
    final j = jsonDecode(File('plugins/wikicv/plugin.json').readAsStringSync()) as Map<String, dynamic>;
    final links = PluginManifest.fromJson(j).links;
    expect(links.kindOf('https://wikicv.org/truyen/abc-xyz'), LinkKind.book);
    expect(links.kindOf('https://wikicv.org/truyen/abc-xyz/'), LinkKind.book);
    expect(links.kindOf('https://wikicv.org/truyen/abc-xyz/chuong-1-abcd'), LinkKind.chapter);
    expect(links.kindOf('https://wikicv.org/tim-kiem?qs=1&genre=x'), LinkKind.list);
    expect(links.kindOf('https://wikicv.org/'), LinkKind.list);
  });
}
