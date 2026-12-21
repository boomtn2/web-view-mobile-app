import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/network/network_status.dart';
import 'package:webview/features/library/domain/library_book.dart';

void main() {
  test('NetworkCubit reports a failed probe as offline', () async {
    final cubit = NetworkCubit(probe: () async => false);
    addTearDown(cubit.close);

    final state = await cubit.stream.firstWhere((value) => value.offline);
    expect(state.connection, NetworkConnection.offline);
  });

  test('offlineChapterUrl prefers the saved chapter being read', () {
    final book = LibraryBook(
      url: 'book',
      title: 'Book',
      addedAt: DateTime(2026),
      lastChapterUrl: 'chapter-2',
      downloaded: {'chapter-1', 'chapter-2'},
    );

    expect(book.offlineChapterUrl, 'chapter-2');
  });
}
