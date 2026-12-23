import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ads/feed_ad.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../comic/presentation/comic_history.dart';
import '../../tts/presentation/listen_history_view.dart';
import '../domain/library_book.dart';
import 'book_history.dart';
import 'book_navigation.dart';
import 'library_cubit.dart';

/// Lịch sử đọc, nghe và dịch truyện tranh.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final visible = TickerMode.valuesOf(context).enabled;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: PaperAppBar(
          seal: '阅',
          title: Text(context.l10n.navHistory),
          bottom: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: 3),
            tabs: [
              Tab(icon: const Icon(Icons.chrome_reader_mode_outlined, size: 20), text: context.l10n.tabRead),
              Tab(icon: const Icon(Icons.headphones_outlined, size: 20), text: context.l10n.tabListen),
              Tab(icon: const Icon(Icons.translate, size: 20), text: context.l10n.tabComics),
              Tab(icon: const Icon(Icons.library_books_outlined, size: 20), text: context.l10n.tabByBook),
            ],
          ),
          actions: [if (visible) const _ClearHistoryButton()],
        ),
        body: visible
            ? const TabBarView(
                children: [
                  _HistoryTab(0, _ReadHistoryList()),
                  _HistoryTab(1, ListenHistoryView()),
                  _HistoryTab(2, ComicHistory()),
                  _HistoryTab(3, BookHistory()),
                ],
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

// TabBarView có thể dựng trang kế bên khi vuốt hoặc nhảy qua nhiều tab.
// Chỉ gắn danh sách và đăng ký lắng nghe khi đã chọn đúng trang.
class _HistoryTab extends StatelessWidget {
  const _HistoryTab(this.index, this.child);

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: tabs,
      child: KeyedSubtree(key: PageStorageKey('history-$index'), child: child),
      builder: (_, content) {
        final active = tabs.indexIsChanging ? tabs.previousIndex : tabs.index;
        return active == index ? content! : const SizedBox.shrink();
      },
    );
  }
}

class _ClearHistoryButton extends StatelessWidget {
  const _ClearHistoryButton();

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (_, child) => controller.index == 2 ? const SizedBox.shrink() : child!,
      child: _button(context),
    );
  }

  Widget _button(BuildContext context) {
    final hasHistory = context.select((LibraryCubit c) => c.state.books.values.any((b) => b.hasHistory));
    if (!hasHistory) return const SizedBox.shrink();
    return IconButton(
      tooltip: context.l10n.clearHistory,
      icon: const Icon(Icons.delete_sweep_outlined),
      onPressed: () async {
        final cubit = context.read<LibraryCubit>();
        final ok = await confirm(
          context,
          title: context.l10n.clearHistoryConfirm,
          message: context.l10n.clearHistoryMessage,
        );
        if (ok) cubit.clearHistory();
      },
    );
  }
}

/// Những gì một dòng lịch sử hiển thị; danh sách chỉ dựng lại khi chúng đổi.
(String, String, String?, String?, DateTime?, bool) _historyView(LibraryBook b) =>
    (b.url, b.title, b.coverUrl, b.lastChapterTitle, b.lastReadAt, b.inShelf);

class _ReadHistoryList extends StatelessWidget {
  const _ReadHistoryList();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      buildWhen: (a, b) => !listEquals(a.history.map(_historyView).toList(), b.history.map(_historyView).toList()),
      builder: (context, state) {
        final books = state.history;
        if (books.isEmpty) return EmptyView(icon: Icons.history, text: context.l10n.noHistory);
        final rows = FeedRows(books.length, 12);
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: rows.length,
          itemBuilder: (context, row) {
            final i = rows.sourceIndex(row);
            if (i == null) return FeedAd(key: ValueKey(row));
            return _HistoryTile(key: ValueKey(books[i].url), book: books[i], seed: i);
          },
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({super.key, required this.book, required this.seed});

  final LibraryBook book;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final b = book;
    return Dismissible(
      key: ValueKey(b.url),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        color: context.paper.cinnabarDeep,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline, color: context.paper.core),
      ),
      onDismissed: (_) => context.read<LibraryCubit>().removeHistory(b.url),
      child: PaperFrame(
        seed: seed,
        child: ListTile(
          leading: BookCover(url: b.coverUrl, width: 40, height: 56),
          title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${b.lastChapterTitle ?? ''}\n${timeAgo(b.lastReadAt)}'
            '${b.inShelf ? ' · ${context.l10n.inShelf}' : ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          trailing: IconButton(
            tooltip: context.l10n.bookInfo,
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.openBook(b),
          ),
          // Lấy bản mới nhất: danh sách không dựng lại theo mọi thay đổi.
          onTap: () => context.continueReading(context.read<LibraryCubit>().state.book(b.url) ?? b),
        ),
      ),
    );
  }
}
