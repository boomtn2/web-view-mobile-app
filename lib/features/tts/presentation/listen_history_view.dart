import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../data/listen_store.dart';
import 'tts_player.dart';
import '../../../l10n/l10n.dart';

/// Lịch sử nghe: mới nhất trước; bấm ▶ để nghe tiếp chỗ dở, chạm để mở trình đọc.
class ListenHistoryView extends StatelessWidget {
  const ListenHistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<ListenStore>();
    return StreamBuilder<List<ListenEntry>>(
      stream: store.watch(),
      initialData: store.history,
      builder: (context, snap) {
        final entries = snap.data ?? const [];
        if (entries.isEmpty) {
          return EmptyView(icon: Icons.headphones_outlined, text: context.l10n.noListenHistory);
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: entries.length,
          itemBuilder: (context, i) => _ListenTile(entry: entries[i], seed: i),
        );
      },
    );
  }
}

class _ListenTile extends StatelessWidget {
  const _ListenTile({required this.entry, required this.seed});

  final ListenEntry entry;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final player = context.read<TtsPlayer>();
    // Chỉ dựng lại ô đang phát khi trạng thái của nó đổi.
    final current = context.select(
      (TtsPlayer p) => p.state.active && p.state.chapterUrl == e.chapterUrl ? p.state.status : null,
    );
    final playing = current == TtsStatus.playing || current == TtsStatus.loading;
    final position = e.paragraph < 0
        ? context.l10n.chapterStart
        : context.l10n.paragraphPositionLower(e.paragraph + 1, e.totalParagraphs);
    return Dismissible(
      key: ValueKey(e.key),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        color: Paper.cinnabarDeep,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline, color: Paper.core),
      ),
      onDismissed: (_) => context.read<ListenStore>().remove(e.key),
      child: PaperFrame(
        seed: seed,
        child: ListTile(
          leading: PaperIconButton(
            tooltip: playing ? context.l10n.pause : context.l10n.continueListen,
            selected: true,
            icon: playing ? Icons.pause : Icons.play_arrow,
            onPressed: () {
              if (current != null) {
                player.toggle();
              } else {
                player.resume(e);
              }
            },
          ),
          title: Text(e.bookTitle.isEmpty ? e.chapterTitle : e.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${e.chapterTitle}\n$position${e.translated ? ' · ${context.l10n.translatedLower}' : ''} · ${timeAgo(e.updatedAt)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          onTap: () => context.push(
            Routes.read(
              e.chapterUrl,
              bookUrl: e.bookUrl.isEmpty ? null : e.bookUrl,
              bookTitle: e.bookTitle,
              progress: e.fraction,
            ),
          ),
        ),
      ),
    );
  }
}
