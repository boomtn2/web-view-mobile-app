import 'dart:io';
import 'dart:math' as math;

import '../../../core/error/exceptions.dart';
import '../../../core/storage/app_storage.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';
import '../domain/ebook_text.dart';

/// Thông tin một ebook đã nhập (giữ trong bộ nhớ; chữ các chương nằm trên đĩa).
class LocalBook {
  const LocalBook({
    required this.id,
    required this.title,
    required this.author,
    required this.language,
    required this.format,
    required this.fileName,
    required this.importedAt,
    required this.chapters,
    required this.characters,
  });

  factory LocalBook.fromJson(Map<String, dynamic> j) => LocalBook(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    author: j['author'] as String? ?? '',
    language: j['language'] as String? ?? 'vi',
    format: j['format'] as String? ?? '',
    fileName: j['fileName'] as String? ?? '',
    importedAt: DateTime.tryParse(j['importedAt'] as String? ?? '') ?? DateTime(2000),
    chapters: [for (final c in (j['chapters'] as List? ?? const [])) '$c'],
    characters: (j['characters'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String title;
  final String author;

  /// 'zh', 'vi' (convert Hán Việt) hoặc 'en' (ngoại ngữ khác): chọn yêu cầu dịch.
  final String language;
  final String format;
  final String fileName;
  final DateTime importedAt;

  /// Tiêu đề các chương, theo thứ tự.
  final List<String> chapters;
  final int characters;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'language': language,
    'format': format,
    'fileName': fileName,
    'importedAt': importedAt.toIso8601String(),
    'chapters': chapters,
    'characters': characters,
  };
}

/// Nguồn "Ebook trên máy": các file TXT/EPUB/DOCX/DOC/PDF người dùng đã nhập.
/// Mỗi chương là một file chữ; đọc, dịch, nghe như truyện trên mạng.
///
/// URL nội bộ: `https://ebook.local/book/<id>` và `…/book/<id>/chapter/<n>`.
class LocalBookSource extends NovelSource {
  LocalBookSource();

  /// Bản dùng chung trong app (màn nhập ebook cần ghi vào đây).
  static final instance = LocalBookSource();

  static const host = 'ebook.local';
  static const _base = 'https://$host';
  static const indexPageSize = 100;

  Directory? _root;
  final Map<String, LocalBook> _books = {};

  static bool isLocal(String url) => Uri.tryParse(url)?.host == host;
  static String bookUrl(String id) => '$_base/book/$id';
  static String chapterUrl(String id, int n) => '$_base/book/$id/chapter/$n';

  List<LocalBook> get books => _books.values.toList()..sort((a, b) => b.importedAt.compareTo(a.importedAt));

  late final Future<void> _indexReady = _loadIndex();
  Future<void> init() => _indexReady;

  Future<void> _loadIndex() async {
    _root = await AppStorage.dir('ebooks');
    await for (final d in _root!.list()) {
      if (d is! Directory) continue;
      await _readMetadata(d);
    }
  }

  Future<void> _readMetadata(Directory d) async {
    final j = await AppStorage.readJson(File(AppStorage.join(d.path, 'book.json')));
    if (j is! Map) return;
    try {
      final b = LocalBook.fromJson(Map<String, dynamic>.from(j));
      _books[b.id] = b;
    } on Object {
      // Bỏ qua metadata hỏng, các ebook khác vẫn đọc được.
    }
  }

  // Mở thẳng một chương không cần duyệt tất cả thư mục ebook.
  Future<void> loadBook(String url) async {
    final id = _tryId(url);
    if (id == null || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id) || _books.containsKey(id)) return;
    await _readMetadata(await _dirOf(id));
  }

  Future<Directory> _dirOf(String id) async {
    _root ??= await AppStorage.dir('ebooks');
    return Directory(AppStorage.join(_root!.path, id));
  }

  /// Lưu ebook đã đọc xong; trả về URL truyện.
  Future<String> save(
    ParsedEbook book, {
    required String language,
    required String format,
    required String fileName,
  }) async {
    final rnd = math.Random().nextInt(1 << 20).toRadixString(36);
    final id = '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}$rnd';
    final dir = await _dirOf(id);
    final tmp = Directory('${dir.path}.tmp');
    if (await tmp.exists()) await tmp.delete(recursive: true);
    await tmp.create(recursive: true);
    for (var i = 0; i < book.chapters.length; i++) {
      await File(AppStorage.join(tmp.path, '${i + 1}.txt')).writeAsString(book.chapters[i].paragraphs.join('\n'));
    }
    final meta = LocalBook(
      id: id,
      title: book.title.isEmpty ? fileName : book.title,
      author: book.author,
      language: language,
      format: format,
      fileName: fileName,
      importedAt: DateTime.now(),
      chapters: [for (final c in book.chapters) c.title],
      characters: book.characters,
    );
    await AppStorage.writeJson(File(AppStorage.join(tmp.path, 'book.json')), meta.toJson());
    await tmp.rename(dir.path);
    _books[id] = meta;
    return bookUrl(id);
  }

  /// Xoá ebook đã nhập (chữ các chương trên máy).
  Future<void> delete(String url) async {
    final id = _parse(url).$1;
    _books.remove(id);
    final dir = await _dirOf(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  String get id => 'local-ebook';
  @override
  String get name => tr.ebookSourceName;
  @override
  String get baseUrl => _base;
  @override
  String get language => 'vi';
  @override
  String languageOf(String url) => _books[_tryId(url)]?.language ?? language;
  @override
  Map<String, String> get categories => {tr.ebookImported: '$_base/list'};
  @override
  String get searchHint => tr.ebookSearchHint;
  @override
  bool ownsHost(String h) => h == host;
  @override
  LinkKind linkKind(String url) {
    final seg = Uri.tryParse(url)?.pathSegments ?? const [];
    if (seg.length >= 4 && seg[2] == 'chapter') return LinkKind.chapter;
    return seg.length >= 2 && seg[0] == 'book' ? LinkKind.book : LinkKind.list;
  }

  String? _tryId(String url) {
    final seg = Uri.tryParse(url)?.pathSegments ?? const [];
    return seg.length >= 2 && seg[0] == 'book' ? seg[1] : null;
  }

  (String, int?) _parse(String url) {
    final seg = Uri.parse(url).pathSegments;
    if (seg.length < 2 || seg[0] != 'book') throw SourceException(tr.ebookNotFound);
    final n = seg.length >= 4 && seg[2] == 'chapter' ? int.tryParse(seg[3]) : null;
    return (seg[1], n);
  }

  LocalBook _book(String id) => _books[id] ?? (throw SourceException(tr.ebookNotFound));

  BookSummary _summary(LocalBook b) => BookSummary(
    url: bookUrl(b.id),
    title: b.title,
    author: b.author,
    status: b.format.toUpperCase(),
    tag: tr.ebookChapterCount(b.chapters.length),
  );

  @override
  Future<BookListPage> fetchBookList(String url) async {
    await init();
    return BookListPage(
      sections: [
        BookSection(title: tr.ebookImported, books: [for (final b in books) _summary(b)]),
      ],
    );
  }

  @override
  Future<BookListPage> search(String query) async {
    await init();
    final q = query.trim().toLowerCase();
    return BookListPage(
      sections: [
        BookSection(
          title: tr.ebookImported,
          books: [
            for (final b in books)
              if ('${b.title} ${b.author} ${b.fileName}'.toLowerCase().contains(q)) _summary(b),
          ],
        ),
      ],
    );
  }

  ChapterIndex _index(LocalBook b, int start) {
    List<ChapterRef> refs(int from, int to) => [
      for (var i = from; i < to; i++) ChapterRef(title: b.chapters[i], url: chapterUrl(b.id, i + 1)),
    ];
    final total = b.chapters.length;
    if (total <= indexPageSize) return ChapterIndex(chapters: refs(0, total), pages: const []);
    return ChapterIndex(
      chapters: refs(start, math.min(start + indexPageSize, total)),
      pages: [
        for (var s = 0; s < total; s += indexPageSize) IndexPage(start: s, size: math.min(indexPageSize, total - s)),
      ],
      activeStart: start,
    );
  }

  @override
  Future<BookDetail> fetchBook(String url) async {
    await loadBook(url);
    final b = _book(_parse(url).$1);
    return BookDetail(
      url: bookUrl(b.id),
      title: b.title,
      author: b.author,
      status: b.format.toUpperCase(),
      latest: b.chapters.isEmpty ? '' : b.chapters.last,
      description: tr.ebookDescription(b.fileName, b.chapters.length, b.characters),
      firstChapterUrl: b.chapters.isEmpty ? null : chapterUrl(b.id, 1),
      index: _index(b, 0),
    );
  }

  @override
  Future<ChapterIndex> fetchChapterIndex(String bookUrl, IndexPage page) async {
    await loadBook(bookUrl);
    return _index(_book(_parse(bookUrl).$1), page.start);
  }

  @override
  Future<ChapterContent> fetchChapter(String url) async {
    await loadBook(url);
    final (id, n) = _parse(url);
    final b = _book(id);
    if (n == null || n < 1 || n > b.chapters.length) throw SourceException(tr.ebookNotFound);
    final file = File(AppStorage.join((await _dirOf(id)).path, '$n.txt'));
    if (!await file.exists()) throw SourceException(tr.ebookNotFound);
    final text = await file.readAsString();
    return ChapterContent(
      url: chapterUrl(id, n),
      bookTitle: b.title,
      bookUrl: bookUrl(id),
      title: b.chapters[n - 1],
      paragraphs: [
        for (final p in text.split('\n'))
          if (p.trim().isNotEmpty) p,
      ],
      prevUrl: n > 1 ? chapterUrl(id, n - 1) : null,
      nextUrl: n < b.chapters.length ? chapterUrl(id, n + 1) : null,
    );
  }
}
