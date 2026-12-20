import 'dart:async';
import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../../source/domain/book.dart';
import '../domain/library_book.dart';
import '../domain/library_repository.dart';

/// Lưu ở `<thư mục app>/library/library.json`; mục lục từng truyện ở
/// `library/books/<khoá>.json`. Ghi gộp sau vài giây để không ghi liên tục.
class LibraryRepositoryImpl implements LibraryRepository {
  static const Duration _saveDelay = Duration(seconds: 2);

  final Map<String, LibraryBook> _books = {};
  final _changes = StreamController<Map<String, LibraryBook>>.broadcast();
  Directory? _dir;
  Timer? _saveTimer;

  @override
  Future<void> init() async {
    _dir = await AppStorage.dir('library');
    await Directory(AppStorage.join(_dir!.path, 'books')).create(recursive: true);
    final data = await AppStorage.readJson(_file);
    if (data is! List) return;
    for (final item in data) {
      if (item is! Map) continue;
      try {
        final b = LibraryBook.fromJson(Map<String, dynamic>.from(item));
        _books[b.url] = b;
      } catch (_) {}
    }
  }

  File get _file => File(AppStorage.join(_dir!.path, 'library.json'));
  File _detailFile(String bookUrl) =>
      File(AppStorage.join(AppStorage.join(_dir!.path, 'books'), '${urlKey(bookUrl)}.json'));

  @override
  Map<String, LibraryBook> get books => Map.unmodifiable(_books);

  @override
  Stream<Map<String, LibraryBook>> watch() => _changes.stream;

  /// Ghi bản mới của [book]; [notify] để màn hình cập nhật theo.
  void _put(LibraryBook book, {bool notify = true, bool saveNow = false}) {
    _books[book.url] = book;
    if (notify) _changes.add(books);
    _saveTimer?.cancel();
    if (saveNow) {
      unawaited(flush());
    } else {
      _saveTimer = Timer(_saveDelay, flush);
    }
  }

  LibraryBook _get(String url, {String title = ''}) =>
      _books[url] ?? LibraryBook(url: url, title: title, addedAt: DateTime.now());

  @override
  Future<void> flush() async {
    _saveTimer?.cancel();
    if (_dir == null) return;
    _books.removeWhere((_, b) => b.isEmpty);
    await AppStorage.writeJson(_file, [for (final b in _books.values) b.toJson()]);
  }

  // --- Tủ sách ---------------------------------------------------------------

  @override
  void setInShelf(BookDetail book, bool value) {
    _put(
      _get(book.url).copyWith(
        title: book.title,
        author: book.author,
        coverUrl: book.coverUrl,
        inShelf: value,
        totalChapters: _countOf(book),
      ),
      saveNow: true,
    );
  }

  @override
  void removeFromShelf(String bookUrl) {
    final b = _books[bookUrl];
    if (b != null) _put(b.copyWith(inShelf: false), saveNow: true);
  }

  /// Số chương nếu mục lục đầy đủ (không chia trang), không thì null.
  int? _countOf(BookDetail book) =>
      book.index.chapters.isNotEmpty && book.index.pages.isEmpty ? book.index.chapters.length : null;

  // --- Lịch sử & tiến độ -----------------------------------------------------

  @override
  void recordChapter({
    required String bookUrl,
    required String bookTitle,
    required String chapterUrl,
    required String chapterTitle,
    double progress = 0,
  }) {
    final b = _get(bookUrl, title: bookTitle);
    _put(
      b.copyWith(
        title: bookTitle.isEmpty ? null : bookTitle,
        lastChapterUrl: chapterUrl,
        lastChapterTitle: chapterTitle,
        lastProgress: b.lastChapterUrl == chapterUrl ? b.lastProgress : progress,
        lastReadAt: DateTime.now(),
        read: {...b.read.where((url) => url != chapterUrl), chapterUrl},
        chapterTitles: {
          ...b.chapterTitles,
          if (b.lastChapterUrl != null && (b.lastChapterTitle?.isNotEmpty ?? false))
            b.lastChapterUrl!: b.lastChapterTitle!,
          if (chapterTitle.isNotEmpty) chapterUrl: chapterTitle,
        },
      ),
      saveNow: true,
    );
  }

  @override
  void updateProgress(String bookUrl, String chapterUrl, double progress) {
    final b = _books[bookUrl];
    if (b == null || b.lastChapterUrl != chapterUrl) return;
    _put(b.copyWith(lastProgress: progress.clamp(0, 1)), notify: false);
  }

  @override
  void removeHistory(String bookUrl) {
    final b = _books[bookUrl];
    if (b != null) _put(b.withoutHistory(), saveNow: true);
  }

  @override
  void clearHistory() {
    for (final b in _books.values.toList()) {
      _books[b.url] = b.withoutHistory();
    }
    _changes.add(books);
    unawaited(flush());
  }

  // --- Tải về ----------------------------------------------------------------

  @override
  void markDownloaded(String bookUrl, String bookTitle, String chapterUrl) {
    final b = _get(bookUrl, title: bookTitle);
    _put(b.copyWith(downloaded: {...b.downloaded, chapterUrl}));
  }

  @override
  void unmarkDownloaded(String bookUrl, Iterable<String> chapterUrls) {
    final b = _books[bookUrl];
    if (b == null) return;
    _put(b.copyWith(downloaded: b.downloaded.difference(chapterUrls.toSet())), saveNow: true);
  }

  // --- Mục lục lưu sẵn -------------------------------------------------------

  @override
  Future<void> saveDetail(BookDetail detail) async {
    if (_dir == null) return;
    final b = _books[detail.url];
    if (b != null) {
      _put(b.copyWith(coverUrl: detail.coverUrl, totalChapters: _countOf(detail)), notify: false);
    }
    await AppStorage.writeJson(_detailFile(detail.url), detail.toJson());
  }

  @override
  Future<BookDetail?> loadDetail(String bookUrl) async {
    if (_dir == null) return null;
    final j = await AppStorage.readJson(_detailFile(bookUrl));
    if (j is! Map) return null;
    try {
      return BookDetail.fromJson(Map<String, dynamic>.from(j));
    } catch (_) {
      return null;
    }
  }
}
