import '../../source/domain/book.dart';

/// Nội dung chương: bộ nhớ đệm → bản đã tải về máy → trang web.
abstract class ChapterRepository {
  /// [refresh]: bỏ qua bộ nhớ đệm và bản offline, tải lại từ web.
  Future<ChapterContent> get(String url, {bool refresh = false});

  /// Tải trước ở nền nếu chưa có; lỗi thì bỏ qua.
  void prefetch(String? url);

  /// Lấy chương để lưu offline: dùng bản trong bộ nhớ / đệm 1 ngày nếu có, không thì tải từ web.
  Future<ChapterContent> fetchRemote(String url);

  Future<bool> isDownloaded(String url);
  Future<void> saveOffline(ChapterContent chapter);
  Future<void> deleteOffline(Iterable<String> urls);
}
