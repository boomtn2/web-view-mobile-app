import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/locale_cubit.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/empty_view.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'download_cubit.dart';
import 'library_cubit.dart';
import '../../../l10n/l10n.dart';

/// Tủ sách: lưới bìa truyện, chạm để đọc tiếp, giữ để xem thêm.
class ShelfPage extends StatelessWidget {
  const ShelfPage({super.key});

  Future<void> _menu(BuildContext context, LibraryBook b) async {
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
            ListTile(
              leading: const Icon(Icons.bookmark_remove_outlined),
              title: Text(context.l10n.removeFromShelf),
              onTap: () => Navigator.pop(context, 'remove'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PaperAppBar(
        seal: '藏',
        title: Text(context.l10n.navShelf),
        actions: [
          IconButton(
            tooltip: context.l10n.language,
            icon: const Icon(Icons.translate),
            onPressed: () => showLanguagePicker(context),
          ),
        ],
      ),
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          final books = state.shelf;
          if (books.isEmpty) {
            return EmptyView(icon: Icons.collections_bookmark_outlined, text: context.l10n.emptyShelf);
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              childAspectRatio: 0.48,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: books.length,
            itemBuilder: (context, i) => _ShelfItem(
              book: books[i],
              onTap: () => context.continueReading(books[i]),
              onLongPress: () => _menu(context, books[i]),
            ),
          );
        },
      ),
    );
  }
}

class _ShelfItem extends StatelessWidget {
  const _ShelfItem({required this.book, required this.onTap, required this.onLongPress});

  final LibraryBook book;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PaperCard(
      seed: book.url.hashCode & 0xff,
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      onTap: onTap,
      onLongPress: onLongPress,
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
                  const Positioned(right: 3, top: 3, child: SealStamp('存', size: 22, color: Paper.jade, angle: 0.08)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: Paper.ink, fontWeight: FontWeight.w600, height: 1.2),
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
