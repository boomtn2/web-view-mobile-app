import 'dart:math' as math;

import '../../../core/error/exceptions.dart';
import '../domain/book.dart';
import '../domain/novel_source.dart';

/// Nguồn truyện local để test, không cần mạng hay WebView: nội dung được sinh
/// tại chỗ (cố định theo số truyện/chương), có độ trễ nhỏ giả lập tải trang.
///
/// Các truyện được thiết kế để thử từng chức năng:
/// - "Kiếm Tiên Giấy": 120 chương, mục lục chia trang 50 chương/trang
///   (thử chuyển trang mục lục, tải nhiều chương, đọc tiếp, lịch sử).
/// - "Trà Quán Bên Sông": 8 chương, chương 2 rất dài (thử chia trang, lật
///   trang, cuộn dọc, cỡ chữ).
/// - "Truyện Thử Lỗi": chương 4 luôn lỗi (thử hàng tải đếm lỗi, màn hình lỗi).
/// - "Truyện Audio Mẫu": 6 chương là file mp3 (thử nghe cả danh sách). Chương
///   1–4 có link ngay trong mục lục, 5–6 chỉ có trong trang chương; chương 6
///   là link hỏng (thử báo lỗi phát).
/// Danh sách "Mới cập nhật" có trang 2 (thử tải thêm danh sách).
class LocalDemoSource extends NovelSource {
  const LocalDemoSource({this.delay = const Duration(milliseconds: 250)});

  /// Độ trễ giả lập mỗi lần "tải trang"; test dùng [Duration.zero].
  final Duration delay;

  static const host = 'demo.local';
  static const _base = 'https://$host';
  static const indexPageSize = 50;

  static const _books = <_DemoBook>[
    _DemoBook(
      id: 1,
      title: 'Kiếm Tiên Giấy',
      hanViet: 'Chỉ Kiếm Tiên',
      author: 'Mặc Lâm',
      status: 'Đang ra',
      tag: 'Tiên hiệp',
      chapters: 120,
      description:
          'Thiếu niên Lục Trúc nhặt được một thanh kiếm gấp bằng giấy dưới gốc cây đào cổ. '
          'Từ đó, mỗi nếp gấp là một chiêu thức, mỗi vết cắt là một đạo kiếm ý.\n\n'
          'Truyện mẫu dùng để thử mục lục nhiều trang, tải về hàng loạt và lưu tiến độ đọc.',
    ),
    _DemoBook(
      id: 2,
      title: 'Trà Quán Bên Sông',
      hanViet: 'Giang Biên Trà Quán',
      author: 'Thanh Vân',
      status: 'Hoàn thành',
      tag: 'Đô thị',
      chapters: 8,
      longChapter: 2,
      description:
          'Một quán trà nhỏ bên bến sông, mỗi vị khách mang theo một câu chuyện.\n\n'
          'Chương 2 rất dài, dùng để thử chia trang, lật trang và cuộn dọc.',
    ),
    _DemoBook(
      id: 3,
      title: 'Truyện Thử Lỗi',
      hanViet: 'Thí Nghiệm',
      author: 'Kiểm Thử',
      status: 'Đang ra',
      tag: 'Thử nghiệm',
      chapters: 6,
      brokenChapter: 4,
      description: 'Chương 4 của truyện này luôn báo lỗi, để thử hàng tải về đếm chương lỗi và màn hình lỗi.',
    ),
    _DemoBook(
      id: 4,
      title: 'Truyện Audio Mẫu',
      hanViet: 'Thính Thư',
      author: 'SoundHelix',
      status: 'Hoàn thành',
      tag: 'Audio',
      chapters: 6,
      audio: true,
      description:
          'Mỗi chương là một file mp3 trên mạng (nhạc mẫu của SoundHelix), để thử nghe cả danh sách, '
          'tua, đổi tốc độ, nghe tiếp và điều khiển trên màn hình khoá. Chương 6 cố ý là link hỏng.',
    ),
  ];

  @override
  String get id => 'local-demo';
  @override
  String get name => 'Truyện mẫu (offline)';
  @override
  String get baseUrl => _base;
  @override
  String get language => 'vi';
  @override
  Map<String, String> get categories => const {'Mới cập nhật': '$_base/list/new', 'Hoàn thành': '$_base/list/full'};
  @override
  String get searchHint => 'Thử: "kiếm", "trà", "lỗi"';
  @override
  bool ownsHost(String h) => h == host;

  static String bookUrl(int id) => '$_base/book/$id';
  static String chapterUrl(int book, int chapter) => '$_base/book/$book/chapter/$chapter';

  Future<void> _wait() => delay == Duration.zero ? Future.value() : Future.delayed(delay);

  _DemoBook _book(int id) =>
      _books.firstWhere((b) => b.id == id, orElse: () => throw SourceException('Không có truyện mẫu số $id.'));

  BookSummary _summary(_DemoBook b) => BookSummary(
    url: bookUrl(b.id),
    title: b.title,
    author: b.author,
    status: b.status,
    tag: b.tag,
    views: '${(b.id * 7919) % 9000 + 1000}',
  );

  @override
  Future<BookListPage> fetchBookList(String url) async {
    await _wait();
    final uri = Uri.parse(url);
    final page = int.tryParse(uri.queryParameters['page'] ?? '') ?? 1;
    if (uri.path.endsWith('/full')) {
      return BookListPage(
        sections: [
          BookSection(
            title: 'Hoàn thành',
            books: [for (final b in _books.where((b) => b.status == 'Hoàn thành')) _summary(b)],
          ),
        ],
      );
    }
    if (page == 1) {
      return BookListPage(
        sections: [
          BookSection(title: 'Mới cập nhật', books: [for (final b in _books) _summary(b)]),
        ],
        nextPageUrl: '$_base/list/new?page=2',
      );
    }
    // Trang 2: lặp lại truyện 1 & 2 để thử "tải thêm" (cùng URL, không trùng lặp dữ liệu).
    return BookListPage(
      sections: [
        BookSection(title: 'Trang $page', books: [for (final b in _books.take(2)) _summary(b)]),
      ],
    );
  }

  @override
  Future<BookListPage> search(String query) async {
    await _wait();
    final q = query.trim().toLowerCase();
    final found = [
      for (final b in _books)
        if (q.isEmpty || '${b.title} ${b.hanViet} ${b.author}'.toLowerCase().contains(q)) _summary(b),
    ];
    return BookListPage(
      sections: [BookSection(title: 'Kết quả cho "$query"', books: found)],
    );
  }

  (int, int?) _parse(String url) {
    final seg = Uri.parse(url).pathSegments;
    if (seg.length < 2 || seg[0] != 'book') throw SourceException('URL truyện mẫu không hợp lệ: $url');
    final book = int.tryParse(seg[1]) ?? -1;
    final chapter = seg.length >= 4 && seg[2] == 'chapter' ? int.tryParse(seg[3]) : null;
    return (book, chapter);
  }

  List<ChapterRef> _refs(_DemoBook b, int start, int end) => [
    for (var i = start; i < end; i++)
      ChapterRef(
        title: 'Chương ${i + 1}: ${_chapterName(b, i + 1)}',
        url: chapterUrl(b.id, i + 1),
        volume: b.chapters > 60 ? 'Quyển ${i ~/ 40 + 1}' : '',
        // Truyện audio: 4 chương đầu có link ngay trong mục lục.
        audioUrl: b.audio && i < 4 ? _audioUrl(b, i + 1) : null,
      ),
  ];

  /// Chương cuối của truyện audio cố ý trỏ tới file không tồn tại.
  static String _audioUrl(_DemoBook b, int n) => n == b.chapters
      ? 'https://www.soundhelix.com/examples/mp3/khong-ton-tai.mp3'
      : 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-$n.mp3';

  ChapterIndex _index(_DemoBook b, int start) {
    if (b.chapters <= indexPageSize) return ChapterIndex(chapters: _refs(b, 0, b.chapters), pages: const []);
    final pages = [
      for (var s = 0; s < b.chapters; s += indexPageSize)
        IndexPage(start: s, size: math.min(indexPageSize, b.chapters - s)),
    ];
    return ChapterIndex(
      chapters: _refs(b, start, math.min(start + indexPageSize, b.chapters)),
      pages: pages,
      activeStart: start,
    );
  }

  @override
  Future<BookDetail> fetchBook(String url) async {
    await _wait();
    final b = _book(_parse(url).$1);
    return BookDetail(
      url: bookUrl(b.id),
      title: b.title,
      author: b.author,
      status: b.status,
      hanViet: b.hanViet,
      updatedAt: '09/12/2026',
      latest: 'Chương ${b.chapters}: ${_chapterName(b, b.chapters)}',
      description: b.description,
      firstChapterUrl: chapterUrl(b.id, 1),
      index: _index(b, 0),
    );
  }

  @override
  Future<ChapterIndex> fetchChapterIndex(String bookUrl, IndexPage page) async {
    await _wait();
    return _index(_book(_parse(bookUrl).$1), page.start);
  }

  @override
  Future<ChapterContent> fetchChapter(String url) async {
    await _wait();
    final (id, n) = _parse(url);
    final b = _book(id);
    if (n == null || n < 1 || n > b.chapters) throw SourceException('Không có chương này: $url');
    if (n == b.brokenChapter) throw SourceException('Lỗi thử nghiệm: chương $n của "${b.title}" cố ý không tải được.');
    return ChapterContent(
      url: chapterUrl(b.id, n),
      bookTitle: b.title,
      bookUrl: bookUrl(b.id),
      title: 'Chương $n: ${_chapterName(b, n)}',
      paragraphs: b.audio ? const [] : _paragraphs(b, n),
      audioUrl: b.audio ? _audioUrl(b, n) : null,
      prevUrl: n > 1 ? chapterUrl(b.id, n - 1) : null,
      nextUrl: n < b.chapters ? chapterUrl(b.id, n + 1) : null,
    );
  }

  // --- Sinh nội dung ----------------------------------------------------------

  static const _names1 = ['Gió', 'Trăng', 'Mây', 'Sương', 'Đèn', 'Mực', 'Giấy', 'Kiếm', 'Trà', 'Sông', 'Núi', 'Tuyết'];
  static const _names2 = [
    'đầu thu',
    'trên lầu',
    'cuối bến',
    'qua cửa',
    'bên song',
    'giữa đêm',
    'nhuộm đỏ',
    'chưa tắt',
    'xa xứ',
    'ngàn dặm',
  ];

  static String _chapterName(_DemoBook b, int n) {
    final r = math.Random(b.id * 10007 + n);
    return '${_names1[r.nextInt(_names1.length)]} ${_names2[r.nextInt(_names2.length)]}';
  }

  static const _who = ['Lục Trúc', 'lão chưởng quỹ', 'cô gái áo xanh', 'gã thư sinh', 'vị khách lạ', 'tiểu nhị'];
  static const _scene = [
    'Ngoài cửa sổ, gió thổi lá đào rơi lả tả xuống mặt hồ phẳng lặng.',
    'Ánh đèn lồng đỏ hắt lên vách giấy những cái bóng dài, chập chờn.',
    'Tiếng mưa gõ đều trên mái ngói, xa xa có tiếng chuông chùa vọng lại.',
    'Hương trà sen thoang thoảng, hoà cùng mùi mực mới mài trên án thư.',
    'Con thuyền nan chậm rãi trôi qua, để lại một vệt nước mảnh như sợi chỉ.',
    'Trên đỉnh núi, mây trắng cuộn lại như những cuộn giấy chưa mở.',
  ];
  static const _act = [
    'khẽ gấp đôi tờ giấy, rồi gấp thêm lần nữa, cho đến khi nó cứng như thép',
    'đặt chén trà xuống, ánh mắt dừng lại trên thanh kiếm treo trên tường',
    'mỉm cười không đáp, chỉ đưa tay vuốt nhẹ nếp áo',
    'lật từng trang sách cũ, ngón tay dừng ở một dòng chữ đã mờ',
    'bước ra hiên, nhìn về phía bến sông nơi có người đang đợi',
    'cắt một đường thật mảnh trên tờ giấy đỏ, một đoá hoa mai hiện ra',
  ];
  static const _say = [
    'Đường còn dài, đừng vội.',
    'Mỗi nếp gấp đều có lý do của nó.',
    'Trà nguội rồi thì pha ấm khác, người đi rồi thì đợi người sau.',
    'Ngươi có nghe thấy không? Tiếng giấy đang thở.',
    'Kiếm không ở trong tay, kiếm ở trong lòng.',
    'Hôm nay trời đẹp, thích hợp để đọc thêm một chương.',
  ];

  static List<String> _paragraphs(_DemoBook b, int n) {
    final r = math.Random(b.id * 1000003 + n * 7919);
    final count = n == b.longChapter ? 220 : 24 + r.nextInt(20);
    String pick(List<String> l) => l[r.nextInt(l.length)];
    return [
      for (var i = 0; i < count; i++)
        switch (r.nextInt(4)) {
          0 => pick(_scene),
          1 => '${_cap(pick(_who))} ${pick(_act)}.',
          2 => '"${pick(_say)}" ${pick(_who)} nói.',
          _ => '${pick(_scene)} ${_cap(pick(_who))} ${pick(_act)}, rồi lặng lẽ nhìn ra xa. (đoạn ${i + 1})',
        },
    ];
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _DemoBook {
  const _DemoBook({
    required this.id,
    required this.title,
    required this.hanViet,
    required this.author,
    required this.status,
    required this.tag,
    required this.chapters,
    required this.description,
    this.longChapter,
    this.brokenChapter,
    this.audio = false,
  });

  final int id;
  final String title;
  final String hanViet;
  final String author;
  final String status;
  final String tag;
  final int chapters;
  final String description;
  final int? longChapter;
  final int? brokenChapter;

  /// Chương là file âm thanh, không có chữ.
  final bool audio;
}
