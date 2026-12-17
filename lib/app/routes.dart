/// Đường dẫn các màn hình. Dữ liệu truyền qua query để mở lại được từ URL.
abstract final class Routes {
  static const shelf = '/shelf';
  static const history = '/history';

  /// Lịch sử, mở sẵn tab nghe.
  static const historyListen = '$history?tab=listen';
  static const downloads = '/downloads';
  static const explore = '/explore';
  static const plugins = '/plugins';

  static String _q(String path, Map<String, String?> params) => Uri(
    path: path,
    queryParameters: {
      for (final e in params.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value,
    },
  ).toString();

  static String book(String url, {String? title}) => _q('/book', {'url': url, 'title': title});

  static String read(String chapterUrl, {String? bookUrl, String? bookTitle, double progress = 0}) => _q('/read', {
    'url': chapterUrl,
    'book': bookUrl,
    'title': bookTitle,
    if (progress > 0) 'p': progress.toStringAsFixed(4),
  });

  static String search(String sourceId) => _q('/search', {'source': sourceId});

  /// Tìm theo bộ lọc (thể loại, tag…) của nguồn.
  static String filterSearch(String sourceId) => _q('/filter', {'source': sourceId});

  /// Kết quả của một URL tìm kiếm đã dựng từ bộ lọc.
  static String filterResults(String sourceId, String url, String title) =>
      _q('/filter-results', {'source': sourceId, 'url': url, 'title': title});

  /// Danh sách "Xem tất cả" của một nhóm truyện.
  static String bookList(String sourceId, String url, String title) =>
      _q('$explore/list', {'source': sourceId, 'url': url, 'title': title});

  /// Trình duyệt để đăng nhập / xác minh; trả về true khi bấm "Xong".
  static String browser(String url, {required String title, String? hint}) =>
      _q('/browser', {'url': url, 'title': title, 'hint': hint});
}
