import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../audiobook/presentation/audio_book_widgets.dart';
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
          itemBuilder: (context, i) => ListenHistoryTile(entry: entries[i], seed: i),
        );
      },
    );
  }
}

/// Một dòng lịch sử nghe: ▶ nghe tiếp / tạm dừng, chạm để mở, vuốt để xoá.
class ListenHistoryTile extends StatelessWidget {
  const ListenHistoryTile({super.key, required this.entry, required this.seed, this.compact = false});

  final ListenEntry entry;
  final int seed;

  /// Gọn một dòng phụ (màn chính): chương · vị trí · lúc nghe.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final player = context.read<TtsPlayer>();
    final audioPlayer = context.read<AudioBookPlayer>();
    // Chỉ dựng lại ô đang phát khi trạng thái của nó đổi.
    final ttsStatus = context.select(
      (TtsPlayer p) => !e.audio && p.state.active && p.state.chapterUrl == e.chapterUrl ? p.state.status : null,
    );
    final audioStatus = context.select(
      (AudioBookPlayer p) => e.audio && p.state.active && p.state.chapterUrl == e.chapterUrl ? p.state.status : null,
    );
    final current = ttsStatus ?? audioStatus;
    final playing =
        ttsStatus == TtsStatus.playing ||
        ttsStatus == TtsStatus.loading ||
        audioStatus == AudioStatus.playing ||
        audioStatus == AudioStatus.loading;
    final String position;
    if (e.audio) {
      final pos = formatDuration(Duration(milliseconds: e.positionMs));
      position = e.durationMs > 0 ? '$pos / ${formatDuration(Duration(milliseconds: e.durationMs))}' : pos;
    } else {
      position = e.paragraph < 0
          ? context.l10n.chapterStart
          : context.l10n.paragraphPositionLower(e.paragraph + 1, e.totalParagraphs);
    }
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
              if (e.audio) {
                current != null ? audioPlayer.toggle() : audioPlayer.resume(e);
              } else if (current != null) {
                player.toggle();
              } else {
                player.resume(e);
              }
            },
          ),
          title: Text(e.bookTitle.isEmpty ? e.chapterTitle : e.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            compact
                ? '${e.chapterTitle} · $position · ${timeAgo(e.updatedAt)}'
                : '${e.chapterTitle}\n$position${e.translated ? ' · ${context.l10n.translatedLower}' : ''} · ${timeAgo(e.updatedAt)}',
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: !compact,
          visualDensity: compact ? VisualDensity.compact : null,
          // Truyện audio: mở trang truyện (mục lục để nghe), không mở trình đọc chữ.
          onTap: () => e.audio && e.bookUrl.isNotEmpty
              ? context.push(Routes.book(e.bookUrl, title: e.bookTitle))
              : context.push(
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
