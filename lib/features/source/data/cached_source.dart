import '../../../core/storage/disk_cache.dart';
import '../domain/book.dart';
import '../domain/novel_source.dart';
import '../domain/plugin.dart';

/// Bọc một nguồn truyện bằng bộ nhớ đệm trên đĩa (hạn [DiskCache.data],
/// 1 ngày): danh sách, kết quả tìm kiếm, thông tin truyện và trang mục lục
/// đã tải trong ngày thì không mở lại trang web (không gọi tới server).
///
/// Nội dung chương do `ChapterRepository` lưu đệm riêng.
/// Người dùng chủ động làm mới thì gọi [invalidate] trước khi tải.
class CachedSource extends NovelSource {
  CachedSource(this.inner, {DiskCache? cache}) : _cache = cache ?? DiskCache.data;

  final NovelSource inner;
  final DiskCache _cache;

  /// URL được yêu cầu tải mới ở lần kế tiếp.
  final Set<String> _bypass = {};

  /// Gộp các yêu cầu trùng đang chạy (vd. mở lại màn hình khi chưa tải xong).
  final Map<String, Future<Object?>> _inflight = {};

  @override
  String get id => inner.id;
  @override
  String get name => inner.name;
  @override
  String get baseUrl => inner.baseUrl;
  @override
  String get language => inner.language;
  @override
  String languageOf(String url) => inner.languageOf(url);
  @override
  LinkKind linkKind(String url) => inner.linkKind(url);
  @override
  Map<String, String> get categories => inner.categories;
  @override
  String? get loginUrl => inner.loginUrl;
  @override
  String get searchHint => inner.searchHint;
  @override
  bool get audio => inner.audio;
  @override
  SearchFilters? get searchFilters => inner.searchFilters;
  @override
  bool ownsHost(String host) => inner.ownsHost(host);

  @override
  void invalidate(String url) => _bypass.add(url);

  Future<T> _get<T extends Object>(
    List<Object?> keyParts, {
    required String? url,
    required Future<T> Function() load,
    required T Function(Map<String, dynamic>) decode,
    required Map<String, dynamic> Function(T) encode,
    bool Function(T)? worthCaching,
  }) {
    final key = DiskCache.encodeKey([id, ...keyParts]);
    final refresh = url != null && _bypass.remove(url);
    final running = _inflight[key];
    if (running != null && !refresh) return running.then((v) => v as T);

    final future = _cache.getOrLoad<T>(
      key,
      refresh: refresh,
      load: load,
      decode: decode,
      encode: encode,
      // Kết quả rỗng (trang lỗi, cần đăng nhập…) thì không giữ.
      shouldStore: worthCaching,
    );
    _inflight[key] = future;
    future.then<void>(
      (_) {
        _inflight.remove(key);
      },
      onError: (_) {
        _inflight.remove(key);
      },
    );
    return future;
  }

  @override
  Future<BookListPage> fetchBookList(String url) => _get(
    ['list', url],
    url: url,
    load: () => inner.fetchBookList(url),
    decode: BookListPage.fromJson,
    encode: (v) => v.toJson(),
    worthCaching: (v) => !v.isEmpty,
  );

  @override
  Future<BookListPage> search(String query) {
    final q = query.trim();
    return _get(
      ['search', q],
      url: 'search:$q',
      load: () => inner.search(q),
      decode: BookListPage.fromJson,
      encode: (v) => v.toJson(),
      worthCaching: (v) => !v.isEmpty,
    );
  }

  @override
  Future<BookDetail> fetchBook(String bookUrl) => _get(
    ['book', bookUrl],
    url: bookUrl,
    load: () => inner.fetchBook(bookUrl),
    decode: BookDetail.fromJson,
    encode: (v) => v.toJson(),
    worthCaching: (v) => v.index.chapters.isNotEmpty || v.index.pages.isNotEmpty,
  );

  @override
  Future<ChapterIndex> fetchChapterIndex(String bookUrl, IndexPage page) => _get(
    ['index', bookUrl, page.start, page.size],
    url: bookUrl,
    load: () => inner.fetchChapterIndex(bookUrl, page),
    decode: ChapterIndex.fromJson,
    encode: (v) => v.toJson(),
    worthCaching: (v) => v.chapters.isNotEmpty,
  );

  @override
  Future<ChapterContent> fetchChapter(String chapterUrl) => inner.fetchChapter(chapterUrl);
}
