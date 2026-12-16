import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/l10n.dart';
import '../../../audiobook/presentation/audio_book_player.dart';
import '../../../audiobook/presentation/audio_book_widgets.dart';
import '../../../source/domain/book.dart';
import '../../../translate/presentation/chatgpt_panel.dart';
import '../../../translate/presentation/translate_cubit.dart';
import '../../../tts/presentation/tts_player.dart';
import '../../../tts/presentation/tts_widgets.dart';
import '../../domain/reader_settings.dart';
import '../reader_cubit.dart';
import '../reader_settings_cubit.dart';

// Các phần quanh trang sách của trình đọc. Mỗi phần chỉ lắng nghe đúng dữ liệu
// của nó, để thay đổi nhỏ (tiến độ dịch, trình phát bật/tắt…) không làm dựng
// lại cả trang sách.

/// Dải phía trên trang: trạng thái dịch, gợi ý nghe bản âm thanh của chương.
class ReaderTopBanners extends StatelessWidget {
  const ReaderTopBanners({super.key, required this.onCodexSettings, required this.onListenAudio});

  final VoidCallback onCodexSettings;
  final ValueChanged<ChapterContent> onListenAudio;

  @override
  Widget build(BuildContext context) {
    final chapter = context.select((ReaderCubit c) => c.state.chapter);
    final translating = context.select((TranslateCubit c) => c.state.enabled);
    final audioActive = context.select((AudioBookPlayer p) => p.state.active);
    final showTranslate = translating && chapter != null;
    final showAudio = chapter?.audioUrl != null && !audioActive;
    if (!showTranslate && !showAudio) return const SizedBox.shrink();
    return SafeArea(
      bottom: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showTranslate) _TranslateBar(chapter: chapter, onCodexSettings: onCodexSettings),
          if (showAudio) _AudioBanner(onListen: () => onListenAudio(chapter!)),
        ],
      ),
    );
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

/// Thanh trạng thái dịch phía trên trang đọc.
class _TranslateBar extends StatelessWidget {
  const _TranslateBar({required this.chapter, required this.onCodexSettings});

  final ChapterContent chapter;
  final VoidCallback onCodexSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<TranslateCubit>().state;
    final engine = context.select((ReaderSettingsCubit c) => c.state.translateEngine);
    final codex = engine == TranslateEngine.codex;
    final cubit = context.read<TranslateCubit>();
    void retranslate({bool force = false}) =>
        cubit.translate(chapter, context.read<ReaderCubit>().source.language, force: force);

    final Widget status;
    final List<Widget> actions;
    if (state.translated != null) {
      status = Text(
        state.showOriginal ? context.l10n.viewingOriginal : context.l10n.translatedWith(engine.label),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
      actions = [
        TextButton(
          onPressed: cubit.toggleOriginal,
          child: Text(state.showOriginal ? context.l10n.showTranslation : context.l10n.showOriginal),
        ),
        TextButton(onPressed: () => retranslate(force: true), child: Text(context.l10n.retranslate)),
      ];
    } else if (state.error != null) {
      final message = state.error.toString();
      // Báo lỗi dài bị cắt: bấm vào để xem đủ.
      status = GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            content: SingleChildScrollView(child: SelectableText(message)),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(context.l10n.ok))],
          ),
        ),
        child: Text(
          message,
          style: TextStyle(color: theme.colorScheme.error),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      );
      actions = [
        codex
            ? TextButton(onPressed: onCodexSettings, child: Text(context.l10n.settings))
            : TextButton(onPressed: () => cubit.setPanelOpen(true), child: Text(context.l10n.openChatgpt)),
        TextButton(onPressed: retranslate, child: Text(context.l10n.retranslate)),
      ];
    } else {
      final p = state.progress;
      status = Text(
        switch (p) {
          null => codex ? context.l10n.sendingToCodex : context.l10n.openingChatgpt,
          _ when p.totalParts > 1 => context.l10n.translatingPart(p.part, p.totalParts),
          _ => context.l10n.translating,
        },
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
      actions = [TextButton(onPressed: cubit.cancel, child: Text(context.l10n.cancel))];
    }

    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            // Báo lỗi dài: chữ một dòng riêng, nút xuống dưới. Còn lại chữ bên trái, nút bên phải
            // (chiếm tối đa nửa thanh, chữ to thì nút xuống dòng thay vì ép chữ thành cột hẹp).
            child: state.error != null && state.translated == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 8, right: 8), child: status),
                      Wrap(alignment: WrapAlignment.end, children: actions),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: status),
                      Flexible(
                        child: Wrap(alignment: WrapAlignment.end, children: actions),
                      ),
                    ],
                  ),
          ),
          // Luôn chừa 2px: thanh tiến trình ẩn/hiện không làm khung đọc đổi
          // kích thước (đổi kích thước là phải chia lại trang, màn hình giật).
          SizedBox(height: 2, child: state.busy ? const LinearProgressIndicator(minHeight: 2) : null),
        ],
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

/// Vạch tải mảnh ở đầu trang khi đang mở chương khác.
class ReaderLoadingBar extends StatelessWidget {
  const ReaderLoadingBar({super.key});

  @override
  Widget build(BuildContext context) {
    final loading = context.select((ReaderCubit c) => c.state.loading && c.state.chapter != null);
    if (!loading) return const SizedBox.shrink();
    return const Align(
      alignment: Alignment.topCenter,
      child: SafeArea(child: LinearProgressIndicator(minHeight: 2)),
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
/// dịch bằng ChatGPT; thu gọn còn 1px để trang vẫn chạy.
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
        Material(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: InkWell(
            onTap: () => context.read<TranslateCubit>().setPanelOpen(!open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.smart_toy_outlined, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('ChatGPT')),
                  Icon(open ? Icons.expand_more : Icons.expand_less),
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
