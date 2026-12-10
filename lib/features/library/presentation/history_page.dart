import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/empty_view.dart';
import '../../tts/presentation/listen_history_view.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'library_cubit.dart';

/// Lịch sử đọc và lịch sử nghe (hai tab): mới nhất lên đầu, vuốt để xoá.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      builder: (context, state) {
        final books = state.history;
        final cubit = context.read<LibraryCubit>();
        final readList = books.isEmpty
            ? const EmptyView(icon: Icons.history, text: 'Chưa đọc truyện nào.')
            : _readList(context, books, cubit);
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: PaperAppBar(
              seal: '阅',
              title: const Text('Lịch sử'),
              bottom: const TabBar(
                tabs: [
                  Tab(icon: Icon(Icons.chrome_reader_mode_outlined, size: 20), text: 'Đọc'),
                  Tab(icon: Icon(Icons.headphones_outlined, size: 20), text: 'Nghe'),
                ],
              ),
              actions: [
                if (books.isNotEmpty)
                  IconButton(
                    tooltip: 'Xoá toàn bộ lịch sử',
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        title: 'Xoá toàn bộ lịch sử đọc?',
                        message: 'Tủ sách và chương đã tải vẫn được giữ.',
                      );
                      if (ok) cubit.clearHistory();
                    },
                  ),
              ],
            ),
            body: TabBarView(children: [readList, const ListenHistoryView()]),
          ),
        );
      },
    );
  }

  Widget _readList(BuildContext context, List<LibraryBook> books, LibraryCubit cubit) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: books.length,
      itemBuilder: (context, i) {
        final b = books[i];
        return Dismissible(
          key: ValueKey(b.url),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            color: Paper.cinnabarDeep,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: const Icon(Icons.delete_outline, color: Paper.core),
          ),
          onDismissed: (_) => cubit.removeHistory(b.url),
          child: PaperFrame(
            seed: i,
            child: ListTile(
              leading: BookCover(url: b.coverUrl, width: 40, height: 56),
              title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${b.lastChapterTitle ?? ''}\n${timeAgo(b.lastReadAt)}'
                '${b.inShelf ? ' · Trong tủ sách' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              isThreeLine: true,
              trailing: IconButton(
                tooltip: 'Thông tin truyện',
                icon: const Icon(Icons.info_outline),
                onPressed: () => context.openBook(b),
              ),
              onTap: () => context.continueReading(b),
            ),
          ),
        );
      },
    );
  }
}
