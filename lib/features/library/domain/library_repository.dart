import '../../source/domain/book.dart';
import 'library_book.dart';

/// Tủ sách, lịch sử đọc, tiến độ, đánh dấu chương đã tải, và mục lục lưu sẵn
/// để mở truyện khi offline.
abstract class LibraryRepository {
  Future<void> init();

  /// Toàn bộ truyện, phát lại mỗi khi có thay đổi đáng hiển thị.
  Stream<Map<String, LibraryBook>> watch();
  Map<String, LibraryBook> get books;

  void setInShelf(BookDetail book, bool value);
  void removeFromShelf(String bookUrl);

  /// Gọi khi mở một chương.
  void recordChapter({
    required String bookUrl,
    required String bookTitle,
    required String chapterUrl,
    required String chapterTitle,
    double progress = 0,
  });

  /// Gọi liên tục khi cuộn/lật trang: lưu gộp, không phát thay đổi.
  void updateProgress(String bookUrl, String chapterUrl, double progress);

  void removeHistory(String bookUrl);
  void clearHistory();

  void markDownloaded(String bookUrl, String bookTitle, String chapterUrl);
  void unmarkDownloaded(String bookUrl, Iterable<String> chapterUrls);

  Future<void> saveDetail(BookDetail detail);
  Future<BookDetail?> loadDetail(String bookUrl);

  /// Ghi ngay các thay đổi đang chờ.
  Future<void> flush();
}
