import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/l10n.dart';
import '../../../library/presentation/library_cubit.dart';
import '../../../source/domain/book.dart';
import '../reader_cubit.dart';

/// Mục lục trong trình đọc: chương đang đọc đậm, chương đã đọc mờ.
class ReaderTocDrawer extends StatelessWidget {
  const ReaderTocDrawer({super.key, required this.onSelect});

  final void Function(String url) onSelect;

  @override
  Widget build(BuildContext context) {
    final bookTitle = context.select((ReaderCubit c) => c.state.bookTitle);
    final (toc, loading) = context.select((ReaderCubit c) => (c.state.toc, c.state.tocLoading));
    final Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (toc == null || toc.index.chapters.isEmpty) {
      body = Center(child: Text(context.l10n.noToc));
    } else {
      body = _TocList(chapters: toc.index.chapters, onSelect: onSelect);
    }
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                bookTitle.isEmpty ? context.l10n.tableOfContents : bookTitle,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Danh sách chương; cuộn sẵn tới chương đang đọc khi mở.
class _TocList extends StatefulWidget {
  const _TocList({required this.chapters, required this.onSelect});

  final List<ChapterRef> chapters;
  final void Function(String url) onSelect;

  @override
  State<_TocList> createState() => _TocListState();
}

class _TocListState extends State<_TocList> {
  static const _extent = 48.0;

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: math.max(0, _currentIndex(context.read<ReaderCubit>().state.url) * _extent - 200),
  );

  int _currentIndex(String url) => widget.chapters.indexWhere((c) => c.url == url);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = context.select((ReaderCubit c) => c.state.url);
    final bookUrl = context.select((ReaderCubit c) => c.state.bookUrl);
    final book = context.select((LibraryCubit c) => bookUrl == null ? null : c.state.book(bookUrl));
    final current = _currentIndex(url);
    final scheme = Theme.of(context).colorScheme;
    final chapters = widget.chapters;
    return ListView.builder(
      controller: _scroll,
      itemExtent: _extent,
      itemCount: chapters.length,
      itemBuilder: (context, i) {
        final c = chapters[i];
        final isCurrent = i == current;
        final read = book?.read.contains(c.url) ?? false;
        return ListTile(
          dense: true,
          selected: isCurrent,
          title: Text(
            c.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: !isCurrent && read ? scheme.onSurfaceVariant.withValues(alpha: 0.6) : null,
              fontWeight: isCurrent ? FontWeight.bold : null,
            ),
          ),
          trailing: (book?.downloaded.contains(c.url) ?? false) ? const Icon(Icons.download_done, size: 16) : null,
          onTap: () {
            Navigator.of(context).pop();
            widget.onSelect(c.url);
          },
        );
      },
    );
  }
}
