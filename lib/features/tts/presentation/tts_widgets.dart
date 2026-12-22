import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/lazy_list.dart';

import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../data/listen_store.dart';
import '../data/sherpa/sherpa_voices.dart';
import '../data/tts_engine.dart';
import 'tts_player.dart';

const _speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5];

/// 1.0 → "1x", 1.25 → "1.25x", 1.5 → "1.5x".
String _speedLabel(double s) {
  var t = s.toStringAsFixed(2);
  if (t.contains('.')) t = t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '${t}x';
}

/// Thanh điều khiển nghe truyện.
///
/// - [compact] = false (trong trình đọc): tiêu đề, tiến độ, lùi/phát/tới đoạn, tốc độ, cài đặt.
/// - [compact] = true (trên thanh điều hướng): một dòng, chạm để mở trình đọc.
class TtsPlayerBar extends StatelessWidget {
  const TtsPlayerBar({super.key, this.compact = false, this.onOpen});

  final bool compact;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final player = context.read<TtsPlayer>();
    return BlocBuilder<TtsPlayer, TtsState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.paragraph != b.paragraph ||
          a.message != b.message ||
          a.chapter != b.chapter ||
          a.prefs.speed != b.prefs.speed,
      builder: (context, s) {
        if (!s.active) return const SizedBox.shrink();
        final textTheme = Theme.of(context).textTheme;
        final title = s.chapter?.title ?? '';
        final total = s.paragraphs.length;
        final position = s.paragraph < 0
            ? context.l10n.ttsTitle
            : context.l10n.paragraphPosition(s.paragraph + 1, total);
        final sub =
            s.message ??
            [
              if (compact && s.bookTitle.isNotEmpty) s.bookTitle,
              position,
              if (!compact) _speedLabel(s.prefs.speed),
              if (s.translated) context.l10n.translatedLower,
            ].join(' · ');
        final isError = s.status == TtsStatus.error;

        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: isError ? context.paper.cinnabarDeep : null),
            ),
          ],
        );
        final playButton = _PlayButton(status: s.status, onPressed: player.toggle, size: compact ? 40 : 52);
        final close = IconButton(
          tooltip: context.l10n.stopListening,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close),
          onPressed: player.stop,
        );
        final progress = LinearProgressIndicator(
          value: s.status == TtsStatus.loading ? null : s.fraction.clamp(0.0, 1.0),
          minHeight: 2,
          color: context.paper.cinnabar,
          backgroundColor: context.paper.edge.withValues(alpha: 0.4),
        );

        if (compact) {
          return PaperSurface(
            seed: 21,
            radius: 6,
            child: InkWell(
              onTap: onOpen,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  progress,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    child: Row(
                      children: [
                        Icon(Icons.headphones, size: 20, color: context.paper.cinnabarDeep),
                        const SizedBox(width: 10),
                        Expanded(child: info),
                        playButton,
                        close,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return PaperSurface(
          seed: 22,
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.headphones, size: 20, color: context.paper.cinnabarDeep),
                    const SizedBox(width: 10),
                    Expanded(child: info),
                    close,
                  ],
                ),
                const SizedBox(height: 6),
                Padding(padding: const EdgeInsets.only(right: 8), child: progress),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () {
                        final i = _speeds.indexWhere((x) => x > s.prefs.speed + 0.01);
                        player.setSpeed(_speeds[i < 0 ? 0 : i]);
                      },
                      child: Text(_speedLabel(s.prefs.speed)),
                    ),
                    PaperIconButton(
                      tooltip: context.l10n.prevParagraph,
                      icon: Icons.skip_previous,
                      onPressed: player.previousParagraph,
                    ),
                    playButton,
                    PaperIconButton(
                      tooltip: context.l10n.nextParagraph,
                      seed: 9,
                      icon: Icons.skip_next,
                      onPressed: player.nextParagraph,
                    ),
                    IconButton(
                      tooltip: context.l10n.voice,
                      icon: const Icon(Icons.record_voice_over_outlined),
                      onPressed: () => showTtsSettingsSheet(context),
                    ),
                  ],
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

  final TtsStatus status;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final playing = status == TtsStatus.playing;
    if (status == TtsStatus.loading) {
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

/// Nhấn giữ một đoạn trong trình đọc: nghe từ đoạn đó hoặc sao chép.
Future<void> showParagraphActions(
  BuildContext context, {
  required String text,
  required VoidCallback onListen,
  required VoidCallback onIllustrate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, maxLines: 4, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.bodyMedium),
            const SizedBox(height: 16),
            PaperButton(
              icon: const Icon(Icons.headphones),
              label: Text(context.l10n.listenFromHere),
              onPressed: () {
                Navigator.pop(c);
                onListen();
              },
            ),
            const SizedBox(height: 8),
            PaperButton.plain(
              icon: const Icon(Icons.palette_outlined),
              label: Text(context.l10n.artTitle),
              onPressed: () {
                Navigator.pop(c);
                onIllustrate();
              },
            ),
            PaperButton.plain(
              icon: const Icon(Icons.copy),
              label: Text(context.l10n.copyParagraph),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                Navigator.pop(c);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Cài đặt giọng đọc: tốc độ, cao độ, chọn giọng, tự nghe chương sau.
Future<void> showTtsSettingsSheet(BuildContext context) async {
  await context.read<ListenStore?>()?.init();
  if (!context.mounted) return;
  final player = context.read<TtsPlayer>();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => BlocProvider.value(value: player, child: const _TtsSettings()),
  );
}

class _TtsSettings extends StatefulWidget {
  const _TtsSettings();

  @override
  State<_TtsSettings> createState() => _TtsSettingsState();
}

class _TtsSettingsState extends State<_TtsSettings> {
  late final TtsPlayer _player = context.read<TtsPlayer>();
  late final String _language = _player.state.paragraphs.isEmpty ? 'vi' : _player.speechLanguage;
  late final Future<List<TtsVoice>> _voices = _player.engine.voices(_language).catchError((_) => <TtsVoice>[]);
  double? _speed;
  double? _pitch;

  @override
  void initState() {
    super.initState();
    _player.engine.sherpaVoices.init();
  }

  @override
  Widget build(BuildContext context) {
    // Chỉ theo cài đặt giọng, không dựng lại theo từng mẩu câu đang đọc.
    final prefs = context.select((TtsPlayer p) => p.state.prefs);
    final textTheme = Theme.of(context).textTheme;
    final speed = _speed ?? prefs.speed;
    final pitch = _pitch ?? prefs.pitch;
    final selectedVoice = prefs.voices[_language];
    final selected = selectedVoice?['name'];
    final selectedSherpa = selectedVoice?['engine'] == TtsVoice.sherpaEngine ? selected : null;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverMainAxisGroup(
                slivers: [
                  lazySliver([
                    (context) => Text(context.l10n.voice, style: textTheme.titleMedium),
                    (context) => const SizedBox(height: 8),
                    (context) => Text(context.l10n.speedValue(_speedLabel(speed))),
                    (context) => Slider(
                      value: speed,
                      min: 0.5,
                      max: 3.0,
                      divisions: 25,
                      label: _speedLabel(speed),
                      onChanged: (v) => setState(() => _speed = v),
                      onChangeEnd: (v) {
                        _speed = null;
                        _player.setSpeed(v);
                      },
                    ),
                    (context) => Text(context.l10n.pitchValue(pitch.toStringAsFixed(2))),
                    (context) => Slider(
                      value: pitch,
                      min: 0.5,
                      max: 2.0,
                      divisions: 15,
                      onChanged: (v) => setState(() => _pitch = v),
                      onChangeEnd: (v) {
                        _pitch = null;
                        _player.setPitch(v);
                      },
                    ),
                    (context) => SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.l10n.autoNextChapter),
                      subtitle: Text(context.l10n.autoNextChapterSubtitle),
                      value: prefs.autoNext,
                      onChanged: _player.setAutoNext,
                    ),
                    (context) => const Divider(),
                    (context) => Text(
                      _language == 'zh' ? context.l10n.chineseVoices : context.l10n.vietnameseVoices,
                      style: textTheme.titleSmall,
                    ),
                  ]),
                  FutureBuilder<List<TtsVoice>>(
                    future: _voices,
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        );
                      }
                      final voices = snap.data!;
                      return SliverList.builder(
                        itemCount: voices.isEmpty ? 2 : voices.length + 1,
                        itemBuilder: (context, i) {
                          if (i == 0) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                selected == null ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                              ),
                              title: Text(context.l10n.deviceDefault),
                              subtitle: _language == 'vi' ? Text(context.l10n.voiceAutoSubtitle) : null,
                              onTap: () => _player.setVoice(_language, null),
                            );
                          }
                          if (voices.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(context.l10n.noVoicesFound),
                            );
                          }
                          final v = voices[i - 1];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: Icon(
                              v.name == selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                            ),
                            title: Text(v.label),
                            subtitle: Text(v.locale),
                            onTap: () => _player.setVoice(_language, v),
                          );
                        },
                      );
                    },
                  ),
                  if (_language == 'vi') ...[
                    const SliverToBoxAdapter(child: Divider()),
                    _SherpaVoices(
                      manager: _player.engine.sherpaVoices,
                      selected: selectedSherpa,
                      onSelect: (id) => _player.setVoice('vi', id == null ? null : TtsVoice(id, 'vi-VN', sherpa: true)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Giọng sherpa-onnx tiếng Việt: tải, chọn, xoá.
class _SherpaVoices extends StatelessWidget {
  const _SherpaVoices({required this.manager, required this.selected, required this.onSelect});

  final SherpaVoiceManager manager;

  /// Giọng sherpa đang được chọn hẳn (null = không).
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) => SliverMainAxisGroup(
        slivers: [
          lazySliver([
            (context) => Text(l10n.sherpaVoicesTitle, style: textTheme.titleSmall),
            (context) => const SizedBox(height: 4),
            (context) => Text(l10n.sherpaVoicesHint, style: textTheme.bodySmall),
          ]),
          SliverList.builder(
            itemCount: sherpaVietnameseVoices.length,
            itemBuilder: (context, i) => _tile(context, sherpaVietnameseVoices[i]),
          ),
        ],
      ),
    );
  }

  /// Giọng HD: ghi rõ chất lượng cao, có nhấn nhá trước dung lượng.
  static String _withHd(BuildContext context, SherpaVoice v, String text) =>
      v.hd ? '${context.l10n.sherpaHd} · $text' : text;

  Widget _tile(BuildContext context, SherpaVoice v) {
    final l10n = context.l10n;
    final installed = manager.isInstalled(v.id);
    final download = manager.download(v.id);
    final error = manager.error(v.id);
    final title = v.recommended ? '${v.name} · ${l10n.sherpaRecommended}' : v.name;
    final String subtitle;
    final Widget trailing;
    if (download != null) {
      final p = download.progress;
      subtitle = download.extracting
          ? l10n.sherpaExtracting
          : p == null
          ? l10n.sherpaDownloadingUnknown
          : l10n.sherpaDownloading((p * 100).round());
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, value: download.extracting ? null : p),
          ),
          IconButton(
            tooltip: l10n.sherpaCancel,
            icon: const Icon(Icons.close),
            onPressed: download.extracting ? null : () => manager.cancel(v.id),
          ),
        ],
      );
    } else if (v.bundled) {
      subtitle = l10n.sherpaBundled;
      trailing = const SizedBox.shrink();
    } else if (installed) {
      subtitle = _withHd(context, v, l10n.sherpaInstalled(v.sizeMb));
      trailing = IconButton(
        tooltip: l10n.sherpaDelete,
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          if (selected == v.id) onSelect(null);
          await manager.remove(v.id);
        },
      );
    } else {
      subtitle = error != null ? l10n.sherpaDownloadFailed(error) : _withHd(context, v, l10n.sherpaSize(v.sizeMb));
      trailing = IconButton(
        tooltip: l10n.sherpaDownload,
        icon: const Icon(Icons.download_outlined),
        onPressed: () => manager.install(v),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(
        !installed
            ? Icons.cloud_download_outlined
            : selected == v.id
            ? Icons.radio_button_checked
            : Icons.radio_button_unchecked,
      ),
      title: Text(title),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: error != null && !installed && download == null ? TextStyle(color: context.paper.cinnabarDeep) : null,
      ),
      trailing: trailing,
      onTap: installed
          ? () => onSelect(v.id)
          : download == null
          ? () => manager.install(v)
          : null,
    );
  }
}
