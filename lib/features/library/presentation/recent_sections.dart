import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../tts/data/listen_store.dart';
import '../../tts/presentation/listen_history_view.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'library_cubit.dart';

/// Số truyện đọc gần đây hiện ở màn chính.
const int recentReadCount = 10;

/// Số truyện nghe gần đây hiện ở màn chính.
const int recentListenCount = 3;

/// Tiêu đề một mục ở màn chính, kèm "Xem tất cả".
class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({super.key, required this.icon, required this.title, this.count, this.onSeeAll});

  final IconData icon;
  final String title;

  /// Số mục, hiện mờ cạnh tiêu đề.
  final int? count;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 18, onSeeAll == null ? 16 : 4, 4),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Icon(icon, size: 20, color: Paper.cinnabar),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(color: Paper.ink, fontWeight: FontWeight.w700),
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Text('$count', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.outline)),
            ],
            const Spacer(),
            if (onSeeAll != null)
              TextButton(
                onPressed: onSeeAll,
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text(context.l10n.seeAll),
              ),
          ],
        ),
      ),
    );
  }
}

(String, String, String?, String?) _recentView(LibraryBook b) => (b.url, b.title, b.coverUrl, b.lastChapterTitle);

/// Đọc gần đây: dải bìa truyện cuộn ngang, chạm để đọc tiếp. Truyện gần nhất đã
/// có thẻ "Đọc tiếp" ở trên nên không lặp lại. Không có gì thì ẩn.
class RecentReadSection extends StatelessWidget {
  const RecentReadSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      buildWhen: (a, b) => !listEquals(_recent(a).map(_recentView).toList(), _recent(b).map(_recentView).toList()),
      builder: (context, state) {
        final books = _recent(state);
        if (books.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeSectionHeader(
              icon: Icons.history,
              title: context.l10n.recentRead,
              onSeeAll: () => context.go(Routes.history),
            ),
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: books.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => _RecentBook(key: ValueKey(books[i].url), book: books[i]),
              ),
            ),
          ],
        );
      },
    );
  }

  static List<LibraryBook> _recent(LibraryState s) => s.history.skip(1).take(recentReadCount).toList();
}

const double _coverW = 78;

class _RecentBook extends StatelessWidget {
  const _RecentBook({super.key, required this.book});

  final LibraryBook book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: _coverW,
      child: InkWell(
        // Lấy bản mới nhất: dải này không dựng lại theo từng thay đổi chỗ đọc.
        onTap: () => context.continueReading(context.read<LibraryCubit>().state.book(book.url) ?? book),
        onLongPress: () => context.openBook(book),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.coverUrl, width: _coverW, height: _coverW * 1.4),
            const SizedBox(height: 4),
            Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: Paper.ink, fontWeight: FontWeight.w600),
            ),
            Text(
              book.lastChapterTitle ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nghe gần đây: vài truyện nghe dở mới nhất, bấm ▶ để nghe tiếp. Không có gì thì ẩn.
class RecentListenSection extends StatelessWidget {
  const RecentListenSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<ListenStore>();
    return StreamBuilder<List<ListenEntry>>(
      stream: store.watch(),
      initialData: store.history,
      builder: (context, snap) {
        final entries = (snap.data ?? const <ListenEntry>[]).take(recentListenCount).toList();
        if (entries.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeSectionHeader(
              icon: Icons.headphones_outlined,
              title: context.l10n.recentListen,
              onSeeAll: () => context.go(Routes.historyListen),
            ),
            for (var i = 0; i < entries.length; i++) ListenHistoryTile(entry: entries[i], seed: i, compact: true),
          ],
        );
      },
    );
  }
}
