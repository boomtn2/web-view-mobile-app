import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/l10n.dart';
import '../../../audiobook/presentation/audio_book_player.dart';
import '../../../audiobook/presentation/audio_book_widgets.dart';
import '../../../source/domain/book.dart';
import '../../../translate/data/translator.dart';
import '../../../translate/presentation/chatgpt_panel.dart';
import '../../../translate/presentation/mirai_status.dart';
import '../../../translate/presentation/translate_cubit.dart';
import '../../../tts/presentation/tts_player.dart';
import '../../../tts/presentation/tts_widgets.dart';
import '../reader_cubit.dart';
import '../reader_settings_cubit.dart';

// Các phần quanh trang sách của trình đọc. Mỗi phần chỉ lắng nghe đúng dữ liệu
// của nó, để thay đổi nhỏ (tiến độ dịch, trình phát bật/tắt…) không làm dựng
// lại cả trang sách.

/// Dải phía trên trang: gợi ý nghe bản âm thanh của chương.
class ReaderTopBanners extends StatelessWidget {
  const ReaderTopBanners({super.key, required this.onListenAudio});

  final ValueChanged<ChapterContent> onListenAudio;

  @override
  Widget build(BuildContext context) {
    final chapter = context.select((ReaderCubit c) => c.state.chapter);
    final audioActive = context.select((AudioBookPlayer p) => p.state.active);
    if (chapter?.audioUrl == null || audioActive) return const SizedBox.shrink();
    return SafeArea(bottom: false, child: _AudioBanner(onListen: () => onListenAudio(chapter!)));
  }
}

/// Chương có bản âm thanh: nút nghe file đó.
class _AudioBanner extends StatelessWidget {
  const _AudioBanner({required this.onListen});

  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) => MaterialBanner(
    leading: const Icon(Icons.library_music_outlined),
    content: Text(context.l10n.audioChapterBanner),
    actions: [TextButton(onPressed: onListen, child: Text(context.l10n.listen))],
  );
}

/// Trạng thái dịch: một viên nhỏ nổi trên đầu trang, chỉ hiện khi đang dịch
/// hoặc dịch lỗi — không chiếm chỗ, không làm chia lại trang. Dịch xong thì ẩn;
/// đổi bản gốc / bản dịch ở menu trình đọc.
class ReaderTranslateStatus extends StatelessWidget {
  const ReaderTranslateStatus({super.key, required this.onCodexSettings, required this.onTurnOff});

  final VoidCallback onCodexSettings;

  /// Tắt dịch (nút ✕ khi dịch lỗi / đã huỷ).
  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    final chapter = context.select((ReaderCubit c) => c.state.chapter);
    final state = context.watch<TranslateCubit>().state;
    // Truyện tranh có thanh trạng thái riêng (ComicTranslateStatus).
    if (!state.enabled || chapter == null || chapter.isComic || state.translated != null) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final engine = context.select((ReaderSettingsCubit c) => c.state.translateEngine);
    final cubit = context.read<TranslateCubit>();
    void retranslate() => cubit.translate(chapter, context.read<ReaderCubit>().language);

    final error = state.error;
    final Widget content;
    if (error != null) {
      final cancelled = error is TranslateException && error.message == l10n.translationCancelled;
      content = ReaderPill(
        error: !cancelled,
        icon: Icon(cancelled ? Icons.translate : Icons.error_outline, size: 18),
        text: cancelled ? l10n.translationCancelled : l10n.translateFailed,
        onTap: cancelled ? null : () => _showError(context, error.toString(), engine, retranslate),
        actions: [
          ReaderPillAction(label: l10n.retranslate, onPressed: retranslate),
          ReaderPillAction(icon: Icons.close, label: l10n.translateOff, onPressed: onTurnOff),
        ],
      );
    } else {
      final p = state.progress;
      content = ReaderPill(
        icon: const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
        status: engine == TranslateEngine.mirai
            ? MiraiStatus(
                cubit.mirai,
                progress: p != null && p.totalParts > 1 ? l10n.translatingPart(p.part, p.totalParts) : null,
                fallback: l10n.loading,
              )
            : null,
        text: switch (p) {
          null => switch (engine) {
            TranslateEngine.mirai => l10n.loading,
            TranslateEngine.codex => l10n.sendingToCodex,
            TranslateEngine.chatgpt => l10n.openingChatgpt,
          },
          _ when p.totalParts > 1 => l10n.translatingPart(p.part, p.totalParts),
          _ => l10n.translating,
        },
        // ChatGPT cần mở khung web khi chưa đăng nhập / bị kẹt.
        onTap: engine == TranslateEngine.chatgpt ? () => cubit.setPanelOpen(true) : null,
        actions: [ReaderPillAction(icon: Icons.close, label: l10n.cancel, onPressed: cubit.cancel)],
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: content),
      ),
    );
  }

  void _showError(BuildContext context, String message, TranslateEngine engine, VoidCallback retranslate) {
    final l10n = context.l10n;
    final cubit = context.read<TranslateCubit>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.translateFailed, style: Theme.of(c).textTheme.titleMedium),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.4),
                child: SingleChildScrollView(child: SelectableText(message)),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(c);
                      engine != TranslateEngine.chatgpt ? onCodexSettings() : cubit.setPanelOpen(true);
                    },
                    child: Text(engine != TranslateEngine.chatgpt ? l10n.settings : l10n.openChatgpt),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(c);
                      cubit.toggleOriginal();
                    },
                    child: Text(l10n.showOriginal),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(c);
                      retranslate();
                    },
                    child: Text(l10n.retranslate),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReaderPillAction {
  const ReaderPillAction({required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
}

/// Viên trạng thái: biểu tượng, một dòng chữ, một nút nhỏ.
class ReaderPill extends StatelessWidget {
  const ReaderPill({
    super.key,
    required this.icon,
    required this.text,
    this.status,
    this.actions = const [],
    this.onTap,
    this.error = false,
  });

  final Widget icon;
  final String text;
  final Widget? status;
  final List<ReaderPillAction> actions;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = error ? scheme.errorContainer : scheme.inverseSurface;
    final fg = error ? scheme.onErrorContainer : scheme.onInverseSurface;
    return Material(
      color: bg.withValues(alpha: 0.94),
      shape: const StadiumBorder(),
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IconTheme.merge(
          data: IconThemeData(color: fg),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: fg, fontSize: 13),
            child: Padding(
              padding: EdgeInsets.only(left: 12, right: actions.isEmpty ? 14 : 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 8),
                  Flexible(child: status ?? Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  for (final action in actions)
                    action.icon != null
                        ? IconButton(
                            tooltip: action.label,
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            color: fg,
                            icon: Icon(action.icon),
                            onPressed: action.onPressed,
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: fg,
                              visualDensity: VisualDensity.compact,
                              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            onPressed: action.onPressed,
                            child: Text(action.label),
                          ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lớp làm tối trang (cài đặt "độ tối").
class ReaderDimOverlay extends StatelessWidget {
  const ReaderDimOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final dim = context.select((ReaderSettingsCubit c) => c.state.dim);
    if (dim <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: ColoredBox(color: Colors.black.withValues(alpha: dim)),
    );
  }
}

/// Nằm trên menu để chặn thao tác lặp trong lúc tải chương.
class ReaderLoadingOverlay extends StatelessWidget {
  const ReaderLoadingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final (loading, chapter, url) = context.select((ReaderCubit c) => (c.state.loading, c.state.chapter, c.state.url));
    if (!loading) return const SizedBox.shrink();
    final reader = context.read<ReaderCubit>();
    final label = url == chapter?.nextUrl
        ? context.l10n.openingNextChapter
        : url == chapter?.prevUrl
        ? context.l10n.openingPrevChapter
        : context.l10n.loading;
    void cancel() {
      if (!reader.state.loading) return;
      if (chapter == null) {
        Navigator.of(context).maybePop();
      } else {
        reader.cancelLoad();
      }
    }

    return PopScope<Object?>(
      canPop: chapter == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || chapter != null) reader.cancelLoad();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ModalBarrier(dismissible: false, color: Colors.black26),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Material(
                shape: const CircleBorder(),
                child: BackButton(onPressed: cancel),
              ),
            ),
          ),
          Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(label),
                    TextButton(onPressed: cancel, child: Text(context.l10n.cancel)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trình phát (truyện audio / giọng đọc) ở đáy trình đọc.
class ReaderPlayerBars extends StatelessWidget {
  const ReaderPlayerBars({super.key});

  @override
  Widget build(BuildContext context) {
    final audioActive = context.select((AudioBookPlayer p) => p.state.active);
    final ttsActive = context.select((TtsPlayer p) => p.state.active);
    if (!audioActive && !ttsActive) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (audioActive) const Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 6), child: AudioBookBar()),
          if (ttsActive) const Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 6), child: TtsPlayerBar()),
        ],
      ),
    );
  }
}

/// Khung WebView ChatGPT ở đáy màn hình. Luôn nằm trong cây widget khi bật
/// dịch bằng ChatGPT; đóng thì thu còn 1px (trang vẫn chạy), không chiếm chỗ.
/// Mở từ menu trình đọc hoặc viên trạng thái dịch.
class ReaderChatGptDock extends StatelessWidget {
  const ReaderChatGptDock({super.key});

  @override
  Widget build(BuildContext context) {
    final translating = context.select((TranslateCubit c) => c.state.enabled);
    final open = context.select((TranslateCubit c) => c.state.panelOpen);
    final engine = context.select((ReaderSettingsCubit c) => c.state.translateEngine);
    if (!translating || engine != TranslateEngine.chatgpt) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (open)
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: InkWell(
              onTap: () => context.read<TranslateCubit>().setPanelOpen(false),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.smart_toy_outlined, size: 18),
                    SizedBox(width: 8),
                    Expanded(child: Text('ChatGPT')),
                    Icon(Icons.expand_more),
                  ],
                ),
              ),
            ),
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: open ? MediaQuery.sizeOf(context).height * 0.6 : 1,
          child: const ChatGptPanel(),
        ),
      ],
    );
  }
}
