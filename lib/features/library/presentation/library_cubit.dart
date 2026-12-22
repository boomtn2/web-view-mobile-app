import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../ebook/data/local_book_source.dart';
import '../../source/domain/book.dart';
import '../domain/library_book.dart';
import '../domain/library_repository.dart';

class LibraryState {
  LibraryState(this.books);

  final Map<String, LibraryBook> books;

  LibraryBook? book(String url) => books[url];

  List<LibraryBook> _sorted(bool Function(LibraryBook) test) =>
      books.values.where(test).toList()..sort((a, b) => b.sortTime.compareTo(a.sortTime));

  /// Tủ sách, đọc gần đây nhất lên đầu.
  List<LibraryBook> get shelf => _sorted((b) => b.inShelf);

  /// Lịch sử đọc, mới nhất lên đầu.
  late final List<LibraryBook> history = List.unmodifiable(_sorted((b) => b.hasHistory));

  // Thẻ Đọc tiếp không cần dựng và sắp xếp danh sách lịch sử.
  LibraryBook? latestForReading({required bool offline}) {
    LibraryBook? latest;
    for (final book in books.values) {
      if (offline ? !_isOffline(book) : !book.hasHistory) continue;
      if (latest == null || book.sortTime.isAfter(latest.sortTime)) latest = book;
    }
    return latest;
  }

  List<LibraryBook> get downloaded => _sorted((b) => b.downloaded.isNotEmpty);

  /// Truyện có ít nhất một chương đọc được không cần mạng.
  static bool _isOffline(LibraryBook b) => b.downloaded.isNotEmpty || LocalBookSource.isLocal(b.url);
  List<LibraryBook> get offline => _sorted(_isOffline);
}

/// Tủ sách và lịch sử cho toàn app; cập nhật theo [LibraryRepository].
class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this._repo) : super(LibraryState(_repo.books)) {
    _sub = _repo.watch().listen((books) => emit(LibraryState(books)));
  }

  final LibraryRepository _repo;
  late final StreamSubscription<void> _sub;

  void setInShelf(BookDetail book, bool value) => _repo.setInShelf(book, value);
  void removeFromShelf(String bookUrl) => _repo.removeFromShelf(bookUrl);
  void removeHistory(String bookUrl) => _repo.removeHistory(bookUrl);
  void clearHistory() => _repo.clearHistory();

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
