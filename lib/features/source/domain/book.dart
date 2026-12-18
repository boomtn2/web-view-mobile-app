/// Các model dữ liệu chung cho mọi nguồn truyện (plugin trả về JSON theo các model này).
library;

String _s(Object? v) => v == null ? '' : v.toString();
String? _sn(Object? v) {
  final s = _s(v).trim();
  return s.isEmpty ? null : s;
}

/// Một truyện trong danh sách (trang chủ, thể loại, kết quả tìm kiếm).
class BookSummary {
  const BookSummary({
    required this.url,
    required this.title,
    this.author = '',
    this.coverUrl,
    this.status = '',
    this.tag = '',
    this.views = '',
  });

  factory BookSummary.fromJson(Map<String, dynamic> j) => BookSummary(
    url: _s(j['url']),
    title: _s(j['title']),
    author: _s(j['author']),
    coverUrl: _sn(j['coverUrl']),
    status: _s(j['status']),
    tag: _s(j['tag']),
    views: _s(j['views']),
  );

  final String url;
  final String title;
  final String author;
  final String? coverUrl;
  final String status;
  final String tag;
  final String views;

  Map<String, dynamic> toJson() => {
    'url': url,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'status': status,
    'tag': tag,
    'views': views,
  };
}

/// Một nhóm truyện trên trang (ví dụ "Vừa được review").
class BookSection {
  const BookSection({required this.title, this.viewAllUrl, required this.books});

  factory BookSection.fromJson(Map<String, dynamic> j) => BookSection(
    title: _s(j['title']),
    viewAllUrl: _sn(j['viewAllUrl']),
    books: [
      for (final b in (j['books'] as List? ?? const [])) BookSummary.fromJson(Map<String, dynamic>.from(b as Map)),
    ],
  );

  final String title;
  final String? viewAllUrl;
  final List<BookSummary> books;

  Map<String, dynamic> toJson() => {
    'title': title,
    'viewAllUrl': viewAllUrl,
    'books': [for (final b in books) b.toJson()],
  };
}

/// Kết quả của một trang danh sách truyện.
class BookListPage {
  const BookListPage({required this.sections, this.nextPageUrl});

  factory BookListPage.fromJson(Map<String, dynamic> j) => BookListPage(
    sections: [
      for (final s in (j['sections'] as List? ?? const [])) BookSection.fromJson(Map<String, dynamic>.from(s as Map)),
    ],
    nextPageUrl: _sn(j['nextPageUrl']),
  );

  final List<BookSection> sections;
  final String? nextPageUrl;

  bool get isEmpty => sections.every((s) => s.books.isEmpty);

  Map<String, dynamic> toJson() => {
    'sections': [for (final s in sections) s.toJson()],
    'nextPageUrl': nextPageUrl,
  };
}

/// Một chương trong mục lục.
class ChapterRef {
  const ChapterRef({required this.title, required this.url, this.volume = '', this.audioUrl});

  factory ChapterRef.fromJson(Map<String, dynamic> j) =>
      ChapterRef(title: _s(j['title']), url: _s(j['url']), volume: _s(j['volume']), audioUrl: _sn(j['audioUrl']));

  final String title;
  final String url;
  final String volume;

  /// File âm thanh (mp3…) của chương, nếu mục lục có sẵn link; không có thì
  /// app mở trang chương để lấy [ChapterContent.audioUrl].
  final String? audioUrl;

  Map<String, dynamic> toJson() => {'title': title, 'url': url, 'volume': volume, 'audioUrl': ?audioUrl};
}

/// Một trang của mục lục (trang web chia mục lục theo khoảng chương).
class IndexPage {
  const IndexPage({required this.start, required this.size});

  final int start;
  final int size;

  String get label => '${start + 1}–${start + size}';
}

/// Một trang mục lục: các chương đang hiển thị và các trang mục lục khác.
class ChapterIndex {
  const ChapterIndex({required this.chapters, required this.pages, this.activeStart});

  factory ChapterIndex.fromJson(Map<String, dynamic> j) {
    final pages = <int, IndexPage>{};
    int? active;
    for (final p in (j['pages'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(p as Map);
      final start = (m['start'] as num).toInt();
      final size = (m['size'] as num).toInt();
      pages.putIfAbsent(start, () => IndexPage(start: start, size: size));
      if (m['active'] == true) active = start;
    }
    final sorted = pages.values.toList()..sort((a, b) => a.start.compareTo(b.start));
    return ChapterIndex(
      chapters: [
        for (final c in (j['chapters'] as List? ?? const [])) ChapterRef.fromJson(Map<String, dynamic>.from(c as Map)),
      ],
      pages: sorted,
      activeStart: active,
    );
  }

  final List<ChapterRef> chapters;
  final List<IndexPage> pages;
  final int? activeStart;

  Map<String, dynamic> toJson() => {
    'chapters': [for (final c in chapters) c.toJson()],
    'pages': [
      for (final p in pages) {'start': p.start, 'size': p.size, 'active': p.start == activeStart},
    ],
  };
}

/// Thông tin chi tiết một truyện, kèm trang mục lục đầu tiên.
class BookDetail {
  const BookDetail({
    required this.url,
    required this.title,
    this.coverUrl,
    this.author = '',
    this.status = '',
    this.hanViet = '',
    this.updatedAt = '',
    this.latest = '',
    this.description = '',
    this.firstChapterUrl,
    required this.index,
  });

  factory BookDetail.fromJson(Map<String, dynamic> j) => BookDetail(
    url: _s(j['url']),
    title: _s(j['title']),
    coverUrl: _sn(j['coverUrl']),
    author: _s(j['author']),
    status: _s(j['status']),
    hanViet: _s(j['hanViet']),
    updatedAt: _s(j['updatedAt']),
    latest: _s(j['latest']),
    description: _s(j['description']),
    firstChapterUrl: _sn(j['firstChapterUrl']),
    index: ChapterIndex.fromJson(Map<String, dynamic>.from(j['index'] as Map? ?? const {})),
  );

  final String url;
  final String title;
  final String? coverUrl;
  final String author;
  final String status;
  final String hanViet;
  final String updatedAt;
  final String latest;
  final String description;
  final String? firstChapterUrl;
  final ChapterIndex index;

  Map<String, dynamic> toJson() => {
    'url': url,
    'title': title,
    'coverUrl': coverUrl,
    'author': author,
    'status': status,
    'hanViet': hanViet,
    'updatedAt': updatedAt,
    'latest': latest,
    'description': description,
    'firstChapterUrl': firstChapterUrl,
    'index': index.toJson(),
  };

  BookDetail copyWith({String? firstChapterUrl, ChapterIndex? index}) => BookDetail(
    url: url,
    title: title,
    coverUrl: coverUrl,
    author: author,
    status: status,
    hanViet: hanViet,
    updatedAt: updatedAt,
    latest: latest,
    description: description,
    firstChapterUrl: firstChapterUrl ?? this.firstChapterUrl,
    index: index ?? this.index,
  );
}

/// Nội dung một chương.
class ChapterContent {
  const ChapterContent({
    required this.url,
    required this.bookTitle,
    required this.title,
    required this.paragraphs,
    this.nextUrl,
    this.prevUrl,
    this.bookUrl,
    this.audioUrl,
    this.images = const [],
  });

  factory ChapterContent.fromJson(Map<String, dynamic> j) => ChapterContent(
    url: _s(j['url']),
    bookTitle: _s(j['bookTitle']),
    title: _s(j['title']),
    paragraphs: [for (final p in (j['paragraphs'] as List? ?? const [])) _s(p)],
    nextUrl: _sn(j['nextUrl']),
    prevUrl: _sn(j['prevUrl']),
    bookUrl: _sn(j['bookUrl']),
    audioUrl: _sn(j['audioUrl']),
    images: [for (final p in (j['images'] as List? ?? const [])) _s(p)],
  );

  final String url;
  final String bookTitle;
  final String title;

  /// Có thể rỗng nếu chương chỉ có bản âm thanh ([audioUrl]).
  final List<String> paragraphs;
  final String? nextUrl;
  final String? prevUrl;
  final String? bookUrl;

  /// File âm thanh của chương (truyện audio), URL tuyệt đối.
  final String? audioUrl;

  /// Truyện tranh: ảnh các trang theo thứ tự đọc, URL tuyệt đối. Rỗng với truyện chữ.
  final List<String> images;

  bool get isComic => images.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'url': url,
    'bookTitle': bookTitle,
    'title': title,
    'paragraphs': paragraphs,
    'nextUrl': nextUrl,
    'prevUrl': prevUrl,
    'bookUrl': bookUrl,
    'audioUrl': ?audioUrl,
    if (images.isNotEmpty) 'images': images,
  };
}
