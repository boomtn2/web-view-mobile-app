import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../source/domain/book.dart';
import '../domain/library_book.dart';
import '../domain/library_repository.dart';

class LibraryState {
  const LibraryState(this.books);

  final Map<String, LibraryBook> books;

  LibraryBook? book(String url) => books[url];

  List<LibraryBook> _sorted(bool Function(LibraryBook) test) =>
      books.values.where(test).toList()..sort((a, b) => b.sortTime.compareTo(a.sortTime));

  /// Tủ sách, đọc gần đây nhất lên đầu.
  List<LibraryBook> get shelf => _sorted((b) => b.inShelf);

  /// Lịch sử đọc, mới nhất lên đầu.
  List<LibraryBook> get history => _sorted((b) => b.hasHistory);

  List<LibraryBook> get downloaded => _sorted((b) => b.downloaded.isNotEmpty);

  /// Truyện chứa chương [chapterUrl] (theo lịch sử / bản tải).
  LibraryBook? bookOfChapter(String chapterUrl) {
    for (final b in books.values) {
      if (b.lastChapterUrl == chapterUrl || b.read.contains(chapterUrl) || b.downloaded.contains(chapterUrl)) {
        return b;
      }
    }
    return null;
  }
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
