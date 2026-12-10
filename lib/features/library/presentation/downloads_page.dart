import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/empty_view.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'download_cubit.dart';
import 'library_cubit.dart';

/// Hàng tải và các truyện đã tải về máy.
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<DownloadCubit>().state.tasks;
    final books = context.watch<LibraryCubit>().state.downloaded;
    final downloads = context.read<DownloadCubit>();
    return Scaffold(
      appBar: PaperAppBar(
        seal: '存',
        title: const Text('Tải về'),
        actions: [
          if (tasks.any((t) => t.status == DownloadStatus.done))
            TextButton(onPressed: downloads.clearFinished, child: const Text('Dọn xong')),
        ],
      ),
      body: tasks.isEmpty && books.isEmpty
          ? const EmptyView(
              icon: Icons.download_for_offline_outlined,
              text: 'Chưa tải truyện nào.\nMở một truyện và bấm biểu tượng tải về để đọc offline.',
            )
          : CustomScrollView(
              slivers: [
                if (tasks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: _SectionTitle('Hàng tải')),
                  SliverList.builder(
                    itemCount: tasks.length,
                    itemBuilder: (_, i) => _TaskTile(task: tasks[tasks.length - 1 - i]),
                  ),
                  const SliverToBoxAdapter(child: InkRule(indent: 16)),
                ],
                if (books.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: _SectionTitle('Đã tải về máy')),
                  SliverList.builder(
                    itemCount: books.length,
                    itemBuilder: (_, i) => _DownloadedTile(book: books[i]),
                  ),
                ],
              ],
            ),
    );
  }
}

class _DownloadedTile extends StatelessWidget {
  const _DownloadedTile({required this.book});

  final LibraryBook book;

  @override
  Widget build(BuildContext context) {
    final b = book;
    final info = [
      if (b.lastChapterTitle != null) b.lastChapterTitle!,
      '${b.downloaded.length} chương offline',
    ].join(' · ');
    return PaperFrame(
      seed: b.url.hashCode & 0xff,
      child: ListTile(
        leading: BookCover(url: b.coverUrl, width: 40, height: 56),
        title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(info, maxLines: 2, overflow: TextOverflow.ellipsis),
        onTap: () => context.continueReading(b),
        trailing: IconButton(
          tooltip: 'Xoá bản tải',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final ok = await confirm(context, title: 'Xoá ${b.downloaded.length} chương đã tải của "${b.title}"?');
            if (ok && context.mounted) await context.read<DownloadCubit>().deleteBook(b.url);
          },
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DownloadCubit>();
    final t = task;
    final status = switch (t.status) {
      DownloadStatus.queued => 'Đang chờ',
      DownloadStatus.running => 'Đang tải',
      DownloadStatus.paused => 'Tạm dừng',
      DownloadStatus.done => 'Xong',
      DownloadStatus.error => t.error ?? 'Lỗi',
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
              '$status · ${t.position}/${t.total}${t.failed > 0 ? ' · lỗi ${t.failed}' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.isActive)
              IconButton(tooltip: 'Tạm dừng', icon: const Icon(Icons.pause), onPressed: () => cubit.pause(t.id)),
            if (t.status == DownloadStatus.paused || t.status == DownloadStatus.error)
              IconButton(tooltip: 'Tiếp tục', icon: const Icon(Icons.play_arrow), onPressed: () => cubit.resume(t.id)),
            IconButton(
              tooltip: t.status == DownloadStatus.done ? 'Ẩn' : 'Huỷ',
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
