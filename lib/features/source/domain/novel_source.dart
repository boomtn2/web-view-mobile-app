import '../../../core/error/exceptions.dart';
import '../../../l10n/l10n.dart';
import 'book.dart';
import 'plugin.dart';

/// Loại trang của một link người dùng dán vào.
enum LinkKind { book, chapter, list }

/// Một trang web truyện: lấy danh sách, tìm kiếm, thông tin truyện, mục lục
/// và nội dung chương. Trong app mỗi nguồn là một plugin (xem `PluginSource`).
abstract class NovelSource {
  const NovelSource();

  String get id;
  String get name;
  String get baseUrl;

  /// Ngôn ngữ nội dung: 'vi' (convert Hán Việt) hoặc 'zh' (tiếng Trung).
  /// Dùng để chọn yêu cầu dịch gửi ChatGPT.
  String get language;

  /// Ngôn ngữ của truyện/chương [url]; nguồn có truyện nhiều ngôn ngữ (ebook
  /// nhập từ file) thì ghi đè.
  String languageOf(String url) => language;

  /// Các trang danh sách, hiển thị thành tab ở màn hình Khám phá.
  Map<String, String> get categories;

  /// Trang đăng nhập (nếu nguồn có tài khoản).
  String? get loginUrl => null;

  String get searchHint => tr.searchHint;

  /// Truyện audio: chương là file âm thanh (mp3…) để nghe, không phải chữ để đọc.
  bool get audio => false;

  /// Bộ lọc tìm kiếm nâng cao (thể loại, tag…); null nếu nguồn không có.
  SearchFilters? get searchFilters => null;

  /// Link [url] là trang truyện, chương hay danh sách (để mở đúng màn hình).
  LinkKind linkKind(String url) => LinkKind.book;

  /// Host thuộc nguồn này (để biết một URL thuộc nguồn nào).
  bool ownsHost(String host);

  Future<BookListPage> fetchBookList(String url);
  Future<BookListPage> search(String query);
  Future<BookDetail> fetchBook(String bookUrl);

  /// Lấy một trang mục lục khác; chỉ dùng khi [BookDetail.index] có `pages`.
  Future<ChapterIndex> fetchChapterIndex(String bookUrl, IndexPage page) =>
      Future.error(SourceException(tr.errNoTocPages(name)));

  Future<ChapterContent> fetchChapter(String chapterUrl);

  /// Người dùng chủ động làm mới [url]: lần tải kế tiếp bỏ qua bộ nhớ đệm.
  void invalidate(String url) {}
}

/// Nguồn thay thế khi chưa cài plugin nào nhận [host]: mọi thao tác báo lỗi.
class MissingSource extends NovelSource {
  const MissingSource(this.host);

  final String host;

  @override
  String get id => '';
  @override
  String get name => host;
  @override
  String get baseUrl => 'https://$host';
  @override
  String get language => 'vi';
  @override
  Map<String, String> get categories => const {};
  @override
  bool ownsHost(String h) => h == host;

  Future<T> _fail<T>() => Future.error(SourceException(tr.errNoPluginForHost(host)));

  @override
  Future<BookListPage> fetchBookList(String url) => _fail();
  @override
  Future<BookListPage> search(String query) => _fail();
  @override
  Future<BookDetail> fetchBook(String bookUrl) => _fail();
  @override
  Future<ChapterContent> fetchChapter(String chapterUrl) => _fail();
}
