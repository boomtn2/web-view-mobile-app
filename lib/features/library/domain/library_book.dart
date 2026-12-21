/// Một truyện app biết tới: trong tủ sách, đã đọc, hoặc có chương đã tải.
class LibraryBook {
  const LibraryBook({
    required this.url,
    required this.title,
    required this.addedAt,
    this.author = '',
    this.coverUrl,
    this.inShelf = false,
    this.lastChapterUrl,
    this.lastChapterTitle,
    this.lastProgress = 0,
    this.lastReadAt,
    this.totalChapters = 0,
    this.read = const {},
    this.chapterTitles = const {},
    this.downloaded = const {},
  });

  factory LibraryBook.fromJson(Map<String, dynamic> j) => LibraryBook(
    url: j['url'] as String,
    title: (j['title'] as String?) ?? '',
    author: (j['author'] as String?) ?? '',
    coverUrl: j['coverUrl'] as String?,
    inShelf: j['inShelf'] == true,
    lastChapterUrl: j['lastChapterUrl'] as String?,
    lastChapterTitle: j['lastChapterTitle'] as String?,
    lastProgress: (j['lastProgress'] as num?)?.toDouble() ?? 0,
    lastReadAt: DateTime.tryParse((j['lastReadAt'] as String?) ?? ''),
    addedAt: DateTime.tryParse((j['addedAt'] as String?) ?? '') ?? DateTime.now(),
    totalChapters: (j['totalChapters'] as num?)?.toInt() ?? 0,
    read: Set.unmodifiable((j['read'] as List? ?? const []).whereType<String>()),
    chapterTitles: Map.unmodifiable({
      if (j['chapterTitles'] case final Map<Object?, Object?> titles)
        for (final e in titles.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
    }),
    downloaded: Set.unmodifiable((j['downloaded'] as List? ?? const []).whereType<String>()),
  );

  final String url;
  final String title;
  final String author;
  final String? coverUrl;
  final bool inShelf;

  /// Chương đang đọc dở và vị trí trong chương (0..1).
  final String? lastChapterUrl;
  final String? lastChapterTitle;
  final double lastProgress;
  final DateTime? lastReadAt;
  final DateTime addedAt;
  final int totalChapters;

  /// URL các chương đã mở đọc.
  final Set<String> read;
  final Map<String, String> chapterTitles;

  /// URL các chương đã tải về máy.
  final Set<String> downloaded;

  bool get hasHistory => lastReadAt != null && lastChapterUrl != null;

  /// Một chương chắc chắn có bản nội dung và ảnh lưu trên máy.
  String? get offlineChapterUrl {
    if (downloaded.isEmpty) return null;
    if (lastChapterUrl != null && downloaded.contains(lastChapterUrl)) return lastChapterUrl;
    return downloaded.first;
  }

  /// Không còn lý do giữ lại bản ghi.
  bool get isEmpty => !inShelf && !hasHistory && downloaded.isEmpty;

  /// Mốc để sắp xếp: lần đọc gần nhất, chưa đọc thì lúc thêm.
  DateTime get sortTime => lastReadAt ?? addedAt;

  LibraryBook copyWith({
    String? title,
    String? author,
    String? coverUrl,
    bool? inShelf,
    String? lastChapterUrl,
    String? lastChapterTitle,
    double? lastProgress,
    DateTime? lastReadAt,
    int? totalChapters,
    Set<String>? read,
    Map<String, String>? chapterTitles,
    Set<String>? downloaded,
  }) => LibraryBook(
    url: url,
    addedAt: addedAt,
    title: title ?? this.title,
    author: author ?? this.author,
    coverUrl: coverUrl ?? this.coverUrl,
    inShelf: inShelf ?? this.inShelf,
    lastChapterUrl: lastChapterUrl ?? this.lastChapterUrl,
    lastChapterTitle: lastChapterTitle ?? this.lastChapterTitle,
    lastProgress: lastProgress ?? this.lastProgress,
    lastReadAt: lastReadAt ?? this.lastReadAt,
    totalChapters: totalChapters ?? this.totalChapters,
    read: read == null ? this.read : Set.unmodifiable(read),
    chapterTitles: chapterTitles == null ? this.chapterTitles : Map.unmodifiable(chapterTitles),
    downloaded: downloaded == null ? this.downloaded : Set.unmodifiable(downloaded),
  );

  /// Bản đã xoá lịch sử đọc (giữ tủ sách và bản tải).
  LibraryBook withoutHistory() => LibraryBook(
    url: url,
    title: title,
    author: author,
    coverUrl: coverUrl,
    addedAt: addedAt,
    inShelf: inShelf,
    totalChapters: totalChapters,
    downloaded: downloaded,
  );

  Map<String, dynamic> toJson() => {
    'url': url,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'inShelf': inShelf,
    'lastChapterUrl': lastChapterUrl,
    'lastChapterTitle': lastChapterTitle,
    'lastProgress': lastProgress,
    'lastReadAt': lastReadAt?.toIso8601String(),
    'addedAt': addedAt.toIso8601String(),
    'totalChapters': totalChapters,
    'read': read.toList(),
    if (chapterTitles.isNotEmpty) 'chapterTitles': chapterTitles,
    'downloaded': downloaded.toList(),
  };
}
