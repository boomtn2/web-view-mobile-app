import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/network_status.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../ebook/data/local_book_source.dart';
import '../../ebook/presentation/add_book.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'download_cubit.dart';
import 'home_section_header.dart';
import 'library_cubit.dart';
import 'quick_menu.dart';

/// Màn hình chính: đọc tiếp + 5 chức năng ([QuickMenu]),
/// rồi tủ sách — lưới bìa truyện, chạm để đọc tiếp, giữ để xem thêm.
class ShelfPage extends StatelessWidget {
  const ShelfPage({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Khi viewport tạm co về 0, lưới không còn chiều rộng sau khi trừ lề.
      if (constraints.maxWidth <= _gridPadding.horizontal) return const SizedBox.shrink();
      return _buildShelf(context);
    },
  );

  Widget _buildShelf(BuildContext context) {
    return Scaffold(
      appBar: PaperAppBar(
        seal: '藏',
        title: Text(context.l10n.navShelf),
        actions: [
          IconButton(
            tooltip: context.l10n.addBook,
            icon: const Icon(Icons.add),
            onPressed: () => showAddBookSheet(context),
          ),
        ],
      ),
      body: const _ShelfGrid(),
    );
  }
}

/// Những gì một ô trong tủ sách hiển thị; lưới chỉ dựng lại khi chúng đổi
/// (không theo từng chương tải về / chỗ đọc của truyện khác).
(String, String, String?, String?, bool) _shelfView(LibraryBook b) =>
    (b.url, b.title, b.coverUrl, b.lastChapterTitle, b.downloaded.isNotEmpty);

const _gridPadding = EdgeInsets.fromLTRB(12, 4, 12, 16);

class _ShelfGrid extends StatelessWidget {
  const _ShelfGrid();

  @override
  Widget build(BuildContext context) {
    NetworkCubit? network;
    try {
      network = context.read<NetworkCubit>();
    } catch (_) {
      network = null;
    }
    if (network == null) return _buildContent(context, false);
    return BlocBuilder<NetworkCubit, NetworkState>(
      bloc: network,
      builder: (context, state) => _buildContent(context, state.offline),
    );
  }

  Widget _buildContent(BuildContext context, bool offline) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      buildWhen: (a, b) =>
          !listEquals(a.shelf.map(_shelfView).toList(), b.shelf.map(_shelfView).toList()) ||
          !listEquals(a.offline.map(_shelfView).toList(), b.offline.map(_shelfView).toList()),
      builder: (context, state) {
        final books = offline ? state.offline : state.shelf;
        return CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: QuickMenu()),
            SliverToBoxAdapter(
              child: HomeSectionHeader(
                icon: Icons.collections_bookmark_outlined,
                title: offline ? context.l10n.offlineBooks : context.l10n.navShelf,
                count: books.isEmpty ? null : books.length,
              ),
            ),
            if (books.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: offline ? Icons.wifi_off_rounded : Icons.collections_bookmark_outlined,
                  text: offline ? context.l10n.noOfflineBooks : context.l10n.emptyShelf,
                ),
              )
            else
              SliverPadding(
                padding: _gridPadding,
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 140,
                    childAspectRatio: 0.48,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: books.length,
                  itemBuilder: (context, i) =>
                      _ShelfItem(key: ValueKey(books[i].url), book: books[i], offline: offline),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ShelfItem extends StatelessWidget {
  const _ShelfItem({super.key, required this.book, required this.offline});

  final LibraryBook book;
  final bool offline;

  /// Bản mới nhất của truyện (chỗ đọc dở có thể đã đổi mà lưới không dựng lại).
  LibraryBook _latest(BuildContext context) => context.read<LibraryCubit>().state.book(book.url) ?? book;

  Future<void> _menu(BuildContext context) async {
    final b = _latest(context);
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(b.title, style: Theme.of(context).textTheme.titleMedium)),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(context.l10n.infoAndToc),
              onTap: () => Navigator.pop(context, 'detail'),
            ),
            if (b.inShelf)
              ListTile(
                leading: const Icon(Icons.bookmark_remove_outlined),
                title: Text(context.l10n.removeFromShelf),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            if (LocalBookSource.isLocal(b.url))
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined),
                title: Text(context.l10n.deleteEbook),
                onTap: () => Navigator.pop(context, 'ebook'),
              ),
            if (b.downloaded.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(context.l10n.deleteDownloadedChapters(b.downloaded.length)),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (v) {
      case 'detail':
        context.openBook(b);
      case 'remove':
        context.read<LibraryCubit>().removeFromShelf(b.url);
      case 'delete':
        await context.read<DownloadCubit>().deleteBook(b.url);
      case 'ebook':
        final ok = await confirm(context, title: context.l10n.deleteEbook, message: b.title);
        if (!ok || !context.mounted) return;
        context.read<LibraryCubit>()
          ..removeFromShelf(b.url)
          ..removeHistory(b.url);
        await LocalBookSource.instance.delete(b.url);
        if (context.mounted) showToast(context, context.l10n.ebookDeleted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PaperCard(
      seed: book.url.hashCode & 0xff,
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      onTap: () => context.continueReading(_latest(context), offline: offline),
      onLongPress: () => _menu(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 0.7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (_, c) => BookCover(url: book.coverUrl, width: c.maxWidth, height: c.maxHeight),
                ),
                if (book.downloaded.isNotEmpty)
                  const Positioned(right: 3, top: 3, child: SealStamp('存', size: 22, jade: true, angle: 0.08)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.paper.ink,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          Text(
            book.lastChapterTitle ?? context.l10n.notRead,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
          ),
        ],
      ),
    );
  }
}
