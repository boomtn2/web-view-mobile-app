import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import 'audio_book_player.dart';

const _speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5];

/// 1.0 → "1x", 1.25 → "1.25x".
String _speedLabel(double s) {
  var t = s.toStringAsFixed(2);
  if (t.contains('.')) t = t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '${t}x';
}

/// 75 s → "1:15", 3725 s → "1:02:05".
String formatDuration(Duration d) {
  final s = d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  return s >= 3600 ? '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
}

double _fraction(Duration pos, Duration? total) =>
    total == null || total.inMilliseconds <= 0 ? 0 : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

/// Thanh nghe truyện audio thu nhỏ (dưới thanh điều hướng, trang truyện, trình
/// đọc). Chạm để mở trình phát đầy đủ.
class AudioBookBar extends StatelessWidget {
  const AudioBookBar({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioBookPlayer>();
    return BlocBuilder<AudioBookPlayer, AudioBookState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.index != b.index ||
          a.message != b.message ||
          a.duration != b.duration ||
          a.current?.title != b.current?.title ||
          a.tracks.length != b.tracks.length,
      builder: (context, s) {
        if (!s.active) return const SizedBox.shrink();
        final textTheme = Theme.of(context).textTheme;
        final isError = s.status == AudioStatus.error;
        final sub =
            s.message ??
            [
              if (s.bookTitle.isNotEmpty) s.bookTitle,
              if (s.tracks.length > 1) context.l10n.audioTrackOf(s.index + 1, s.tracks.length),
            ].join(' · ');
        return PaperSurface(
          seed: 23,
          radius: 6,
          child: InkWell(
            onTap: () => showAudioPlayerSheet(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreamBuilder<Duration>(
                  stream: player.player.positionStream,
                  builder: (context, snap) => LinearProgressIndicator(
                    value: s.status == AudioStatus.loading ? null : _fraction(snap.data ?? Duration.zero, s.duration),
                    minHeight: 2,
                    color: context.paper.cinnabar,
                    backgroundColor: context.paper.edge.withValues(alpha: 0.4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  child: Row(
                    children: [
                      Icon(Icons.library_music_outlined, size: 20, color: context.paper.cinnabarDeep),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.current?.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall,
                            ),
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(color: isError ? context.paper.cinnabarDeep : null),
                            ),
                          ],
                        ),
                      ),
                      _PlayButton(status: s.status, onPressed: player.toggle, size: 40),
                      IconButton(
                        tooltip: context.l10n.stopListening,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close),
                        onPressed: player.stop,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.status, required this.onPressed, required this.size});

  final AudioStatus status;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (status == AudioStatus.loading) {
      return SizedBox.square(
        dimension: size,
        child: InkResponse(
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.all(size * 0.28),
            child: CircularProgressIndicator(strokeWidth: 2.5, color: context.paper.cinnabar),
          ),
        ),
      );
    }
    final playing = status == AudioStatus.playing;
    return PaperIconButton(
      tooltip: playing ? context.l10n.pause : context.l10n.play,
      size: size,
      seed: 5,
      selected: true,
      icon: playing ? Icons.pause : Icons.play_arrow,
      onPressed: onPressed,
    );
  }
}

/// Trình phát đầy đủ: bìa, thanh tua, điều khiển, tốc độ và danh sách phát.
Future<void> showAudioPlayerSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    builder: (context, scroll) => _PlayerSheet(scroll: scroll),
  ),
);

class _PlayerSheet extends StatelessWidget {
  const _PlayerSheet({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioBookPlayer>();
    final s = context.watch<AudioBookPlayer>().state;
    final theme = Theme.of(context);
    if (!s.active) {
      // Đã tắt nghe từ thông báo / nút đóng: đóng luôn trình phát.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox.shrink();
    }
    final current = s.current!;
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              children: [
                BookCover(url: s.coverUrl, width: 120, height: 168),
                const SizedBox(height: 12),
                Text(
                  current.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                if (s.bookTitle.isNotEmpty)
                  Text(
                    s.bookTitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                if (s.message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      s.message!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: s.status == AudioStatus.error ? context.paper.cinnabarDeep : null,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                _SeekBar(player: player, duration: s.duration),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: context.l10n.previousTrack,
                      icon: const Icon(Icons.skip_previous),
                      onPressed: player.previous,
                    ),
                    IconButton(
                      tooltip: context.l10n.rewind15,
                      icon: const Icon(Icons.replay_10),
                      onPressed: () => player.seekBy(const Duration(seconds: -15)),
                    ),
                    _PlayButton(status: s.status, onPressed: player.toggle, size: 56),
                    IconButton(
                      tooltip: context.l10n.forward30,
                      icon: const Icon(Icons.forward_30),
                      onPressed: () => player.seekBy(const Duration(seconds: 30)),
                    ),
                    IconButton(
                      tooltip: context.l10n.nextTrack,
                      icon: const Icon(Icons.skip_next),
                      onPressed: player.next,
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.speed, size: 18),
                      label: Text('${context.l10n.speedLabel}: ${_speedLabel(s.speed)}'),
                      onPressed: () {
                        final i = _speeds.indexWhere((x) => x > s.speed + 0.01);
                        player.setSpeed(_speeds[i < 0 ? 0 : i]);
                      },
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.close, size: 18),
                      label: Text(context.l10n.stopListening),
                      onPressed: player.stop,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (s.tracks.length > 1) ...[
          const SliverToBoxAdapter(child: Divider()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                '${context.l10n.playlist} · ${context.l10n.audioTrackOf(s.index + 1, s.tracks.length)}',
                style: theme.textTheme.titleSmall,
              ),
            ),
          ),
          SliverList.builder(
            itemCount: s.tracks.length,
            itemBuilder: (context, i) {
              final t = s.tracks[i];
              final isCurrent = i == s.index;
              return ListTile(
                dense: true,
                selected: isCurrent,
                leading: SizedBox(
                  width: 32,
                  child: isCurrent
                      ? Icon(Icons.graphic_eq, color: context.paper.cinnabar)
                      : Text('${i + 1}', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                ),
                title: Text(t.title.isEmpty ? '…' : t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: isCurrent ? player.toggle : () => player.jumpTo(i),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ],
    );
  }
}

/// Thanh tua: kéo để chọn vị trí, thả ra mới tua (tránh tải lại liên tục).
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.player, required this.duration});

  final AudioBookPlayer player;
  final Duration? duration;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final total = widget.duration;
    final textStyle = Theme.of(context).textTheme.bodySmall;
    return StreamBuilder<Duration>(
      stream: widget.player.player.positionStream,
      builder: (context, snap) {
        final pos = snap.data ?? Duration.zero;
        final maxMs = (total?.inMilliseconds ?? 0).toDouble();
        final valueMs = (_dragMs ?? pos.inMilliseconds.toDouble()).clamp(0.0, maxMs <= 0 ? 0.0 : maxMs);
        return Column(
          children: [
            Slider(
              value: valueMs,
              max: maxMs <= 0 ? 1 : maxMs,
              onChanged: maxMs <= 0 ? null : (v) => setState(() => _dragMs = v),
              onChangeEnd: maxMs <= 0
                  ? null
                  : (v) {
                      setState(() => _dragMs = null);
                      widget.player.seek(Duration(milliseconds: v.round()));
                    },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatDuration(Duration(milliseconds: valueMs.round())), style: textStyle),
                  Text(total == null ? '--:--' : formatDuration(total), style: textStyle),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
