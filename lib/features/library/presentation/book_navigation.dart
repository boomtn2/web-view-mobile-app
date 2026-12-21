import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../domain/library_book.dart';

extension LibraryBookNavigation on BuildContext {
  void openBook(LibraryBook b) => push(Routes.book(b.url, title: b.title));

  /// Đọc tiếp chỗ đang dở; chưa đọc thì mở trang truyện.
  void continueReading(LibraryBook b, {bool offline = false}) {
    final url = offline ? b.offlineChapterUrl : b.lastChapterUrl;
    if (url == null) return openBook(b);
    push(
      Routes.read(
        url,
        bookUrl: b.url,
        bookTitle: b.title,
        progress: offline && url != b.lastChapterUrl ? 0 : b.lastProgress,
      ),
    );
  }
}
