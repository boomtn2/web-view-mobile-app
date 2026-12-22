import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ads/ad_banner.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'download_cubit.dart';
import 'library_cubit.dart';

/// Hàng tải và các truyện đã tải về máy.
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Khung trang chỉ đổi khi chuyển giữa "trống" và "có nội dung"; tiến độ
    // tải chỉ dựng lại hàng tải, danh sách truyện đã tải dựng lại riêng.
    final hasTasks = context.select((DownloadCubit c) => c.state.tasks.isNotEmpty);
    final hasBooks = context.select((LibraryCubit c) => c.state.books.values.any((b) => b.downloaded.isNotEmpty));
    return Scaffold(
      appBar: PaperAppBar(seal: '存', title: Text(context.l10n.navDownloads), actions: const [_ClearFinishedButton()]),
      body: Column(
        children: [
          Expanded(
            child: !hasTasks && !hasBooks
                ? EmptyView(icon: Icons.download_for_offline_outlined, text: context.l10n.noDownloads)
                : CustomScrollView(
                    slivers: [if (hasTasks) const _TaskSection(), if (hasBooks) const _DownloadedSection()],
                  ),
          ),
          const AdBanner(),
        ],
      ),
    );
  }
}

class _ClearFinishedButton extends StatelessWidget {
  const _ClearFinishedButton();

  @override
  Widget build(BuildContext context) {
    final hasDone = context.select((DownloadCubit c) => c.state.tasks.any((t) => t.status == DownloadStatus.done));
    if (!hasDone) return const SizedBox.shrink();
    return TextButton(onPressed: context.read<DownloadCubit>().clearFinished, child: Text(context.l10n.clearFinished));
  }
}

/// Hàng tải (mới nhất lên đầu). Dựng lại theo tiến độ tải.
class _TaskSection extends StatelessWidget {
  const _TaskSection();

  @override
  Widget build(BuildContext context) {
    final tasks = context.select((DownloadCubit c) => c.state.tasks);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _SectionTitle(context.l10n.downloadQueue)),
        SliverList.builder(
          itemCount: tasks.length,
          itemBuilder: (_, i) {
            final task = tasks[tasks.length - 1 - i];
            return _TaskTile(key: ValueKey(task.id), task: task);
          },
        ),
        const SliverToBoxAdapter(child: InkRule(indent: 16)),
      ],
    );
  }
}

/// Những gì một dòng truyện đã tải hiển thị.
(String, String, String?, String?, int) _downloadedView(LibraryBook b) =>
    (b.url, b.title, b.coverUrl, b.lastChapterTitle, b.downloaded.length);

/// Truyện đã tải về máy. Chỉ dựng lại khi danh sách / số chương tải đổi.
class _DownloadedSection extends StatelessWidget {
  const _DownloadedSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      buildWhen: (a, b) =>
          !listEquals(a.downloaded.map(_downloadedView).toList(), b.downloaded.map(_downloadedView).toList()),
      builder: (context, state) {
        final books = state.downloaded;
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(child: _SectionTitle(context.l10n.downloadedOnDevice)),
            SliverList.builder(
              itemCount: books.length,
              itemBuilder: (_, i) => _DownloadedTile(key: ValueKey(books[i].url), book: books[i]),
            ),
          ],
        );
      },
    );
  }
}

class _DownloadedTile extends StatelessWidget {
  const _DownloadedTile({super.key, required this.book});

  final LibraryBook book;

  @override
  Widget build(BuildContext context) {
    final b = book;
    final info = [
      if (b.lastChapterTitle != null) b.lastChapterTitle!,
      context.l10n.offlineChapters(b.downloaded.length),
    ].join(' · ');
    return PaperFrame(
      seed: b.url.hashCode & 0xff,
      child: ListTile(
        leading: BookCover(url: b.coverUrl, width: 40, height: 56),
        title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(info, maxLines: 2, overflow: TextOverflow.ellipsis),
        onTap: () => context.continueReading(context.read<LibraryCubit>().state.book(b.url) ?? b),
        trailing: IconButton(
          tooltip: context.l10n.deleteDownload,
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final ok = await confirm(context, title: context.l10n.confirmDeleteDownloads(b.downloaded.length, b.title));
            if (ok && context.mounted) await context.read<DownloadCubit>().deleteBook(b.url);
          },
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DownloadCubit>();
    final t = task;
    final status = switch (t.status) {
      DownloadStatus.queued => context.l10n.statusQueued,
      DownloadStatus.running => context.l10n.statusRunning,
      DownloadStatus.paused => context.l10n.statusPaused,
      DownloadStatus.networkPaused => context.l10n.networkPaused,
      DownloadStatus.done => context.l10n.done,
      DownloadStatus.error => t.error ?? context.l10n.error,
    };
    return PaperFrame(
      seed: t.id.hashCode & 0xff,
      child: ListTile(
        title: Text(t.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            LinearProgressIndicator(value: t.fraction),
            const SizedBox(height: 4),
            Text(
              '$status · ${t.position}/${t.total}${t.failed > 0 ? ' · ${context.l10n.failedCount(t.failed)}' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.isActive)
              IconButton(
                tooltip: context.l10n.pause,
                icon: const Icon(Icons.pause),
                onPressed: () => cubit.pause(t.id),
              ),
            if (t.status == DownloadStatus.paused || t.status == DownloadStatus.error)
              IconButton(
                tooltip: context.l10n.resume,
                icon: const Icon(Icons.play_arrow),
                onPressed: () => cubit.resume(t.id),
              ),
            IconButton(
              tooltip: t.status == DownloadStatus.done ? context.l10n.hide : context.l10n.cancel,
              icon: const Icon(Icons.close),
              onPressed: () => cubit.cancel(t.id),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
