import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/paper/paper.dart';
import '../../../../l10n/l10n.dart';
import '../../../comic/domain/comic_translate_mode.dart';
import '../../../comic/presentation/comic_translate_cubit.dart';
import '../../../translate/presentation/mirai_status.dart';
import '../../../translate/presentation/translate_cubit.dart';
import '../../domain/reader_settings.dart';
import '../reader_cubit.dart';
import '../reader_settings_cubit.dart';
import 'reader_style.dart';

/// Trang đang xem và tổng số trang (chế độ trượt / lật).
typedef ReaderPagePosition = ({int page, int count});

/// Các mục trong menu "thêm" của trình đọc.
enum ReaderMenuAction { review, illustration, batch, rescan, reload, web, book, prompt, engine, codex, panel }

/// Menu trình đọc (thanh trên + thanh dưới) phủ lên trang.
///
/// Mỗi phần tự lắng nghe đúng dữ liệu nó cần, nên mở/đóng menu hay kéo thanh
/// trang không làm dựng lại trang sách bên dưới. Vùng giữa không chắn: chạm
/// hay vuốt trang sách bên dưới đều ẩn menu (xem `ReaderPage`).
class ReaderMenu extends StatelessWidget {
  const ReaderMenu({
    super.key,
    required this.position,
    required this.fraction,
    required this.onListen,
    required this.onToggleTranslate,
    required this.onAction,
    required this.onSeek,
    required this.onChapter,
    required this.onOpenToc,
    required this.onAppearance,
    required this.onComicImageSettings,
  });

  final ValueListenable<ReaderPagePosition> position;

  /// Vị trí trong chương lúc mở menu (chế độ cuộn).
  final double fraction;
  final VoidCallback onListen;
  final ValueChanged<bool> onToggleTranslate;
  final ValueChanged<ReaderMenuAction> onAction;
  final ValueChanged<double> onSeek;
  final ValueChanged<String> onChapter;
  final VoidCallback onOpenToc;
  final VoidCallback onAppearance;
  final VoidCallback onComicImageSettings;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Align(
        alignment: Alignment.topCenter,
        child: _TopMenu(onListen: onListen, onToggleTranslate: onToggleTranslate, onAction: onAction),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: _BottomMenu(
          position: position,
          fraction: fraction,
          onSeek: onSeek,
          onChapter: onChapter,
          onOpenToc: onOpenToc,
          onAppearance: onAppearance,
          onComicImageSettings: onComicImageSettings,
        ),
      ),
    ],
  );
}

class _TopMenu extends StatelessWidget {
  const _TopMenu({required this.onListen, required this.onToggleTranslate, required this.onAction});

  final VoidCallback onListen;
  final ValueChanged<bool> onToggleTranslate;
  final ValueChanged<ReaderMenuAction> onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (bookTitle, chapterTitle, hasBook) = context.select(
      (ReaderCubit c) => (c.state.bookTitle, c.state.chapter?.title, c.state.bookUrl != null),
    );
    final engine = context.select((ReaderSettingsCubit c) => c.state.translateEngine);
    final translating = context.select((TranslateCubit c) => c.state.enabled);
    return _MenuSheet(
      atTop: true,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const BackButton(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        bookTitle.isEmpty ? context.l10n.readerTitle : bookTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      if (chapterTitle != null)
                        Text(chapterTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.listen,
                  icon: const Icon(Icons.headphones_outlined),
                  onPressed: onListen,
                ),
                IconButton(
                  tooltip: translating ? context.l10n.translateOff : context.l10n.translateWith(engine.label),
                  isSelected: translating,
                  icon: const Icon(Icons.translate),
                  selectedIcon: const Icon(Icons.g_translate),
                  onPressed: () => onToggleTranslate(!translating),
                ),
                PopupMenuButton<ReaderMenuAction>(
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    PopupMenuItem(value: ReaderMenuAction.review, child: Text(context.l10n.chapterReview)),
                    PopupMenuItem(value: ReaderMenuAction.batch, child: Text(context.l10n.batchTranslate)),
                    if (context.read<ReaderCubit>().state.chapter?.isComic == false)
                      PopupMenuItem(value: ReaderMenuAction.illustration, child: Text(context.l10n.artTitle)),
                    if (translating && (context.read<ReaderCubit>().state.chapter?.isComic ?? false))
                      PopupMenuItem(
                        value: ReaderMenuAction.rescan,
                        enabled: !context.read<ComicTranslateCubit>().state.running,
                        child: Text(context.l10n.comicRescan),
                      ),
                    PopupMenuItem(value: ReaderMenuAction.reload, child: Text(context.l10n.reloadChapter)),
                    PopupMenuItem(value: ReaderMenuAction.web, child: Text(context.l10n.openWebsite)),
                    if (hasBook) PopupMenuItem(value: ReaderMenuAction.book, child: Text(context.l10n.bookInfo)),
                    PopupMenuItem(value: ReaderMenuAction.prompt, child: Text(context.l10n.editTranslatePrompt)),
                    PopupMenuItem(
                      value: ReaderMenuAction.engine,
                      child: Text(context.l10n.translateEngineValue(engine.label)),
                    ),
                    if (engine != TranslateEngine.chatgpt)
                      PopupMenuItem(
                        value: ReaderMenuAction.codex,
                        child: Text(
                          engine == TranslateEngine.mirai ? context.l10n.miraiSettings : context.l10n.codexSettings,
                        ),
                      ),
                    if (engine == TranslateEngine.chatgpt)
                      PopupMenuItem(value: ReaderMenuAction.panel, child: Text(context.l10n.openChatgptLogin)),
                  ],
                ),
              ],
            ),
            if (translating)
              context.select((ReaderCubit c) => c.state.chapter?.isComic ?? false)
                  ? const _ComicTranslateSwitch()
                  : const _TranslateSwitch(),
            if (translating && engine == TranslateEngine.mirai)
              MiraiStatus(
                context.read<ReaderCubit>().state.chapter?.isComic == true
                    ? context.read<ComicTranslateCubit>().mirai
                    : context.read<TranslateCubit>().mirai,
              ),
          ],
        ),
      ),
    );
  }
}

/// Chuyển bản gốc / bản dịch và dịch lại — chỉ hiện trong menu, không chiếm
/// chỗ trên trang đọc.
class _TranslateSwitch extends StatelessWidget {
  const _TranslateSwitch();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (ready, showOriginal, busy) = context.select(
      (TranslateCubit c) => (c.state.translated != null, c.state.showOriginal, c.state.busy),
    );
    final engine = context.select((ReaderSettingsCubit c) => c.state.translateEngine);
    final cubit = context.read<TranslateCubit>();
    final reader = context.read<ReaderCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(value: true, label: Text(l10n.originalShort)),
                ButtonSegment(
                  value: false,
                  label: Text(busy ? l10n.translatingShort : l10n.translationShort),
                  enabled: ready,
                ),
              ],
              selected: {showOriginal || !ready},
              onSelectionChanged: (v) {
                if (v.first != showOriginal) cubit.toggleOriginal();
              },
            ),
          ),
          IconButton(
            tooltip: '${l10n.retranslate} (${engine.label})',
            icon: const Icon(Icons.refresh),
            onPressed: busy
                ? null
                : () {
                    final chapter = reader.state.chapter;
                    if (chapter != null) cubit.translate(chapter, reader.language, force: true);
                  },
          ),
        ],
      ),
    );
  }
}

/// Truyện tranh: xem ảnh gốc / bản dịch, dịch lại (bỏ bản đã lưu).
class _ComicTranslateSwitch extends StatelessWidget {
  const _ComicTranslateSwitch();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (showOriginal, busy) = context.select((ComicTranslateCubit c) => (c.state.showOriginal, c.state.running));
    final cubit = context.read<ComicTranslateCubit>();
    final reader = context.read<ReaderCubit>();
    final settings = context.watch<ReaderSettingsCubit>();
    final mode = settings.state.comicTranslateMode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(value: true, label: Text(l10n.originalShort)),
                ButtonSegment(value: false, label: Text(busy ? l10n.translatingShort : l10n.translationShort)),
              ],
              selected: {showOriginal},
              onSelectionChanged: (v) => cubit.setShowOriginal(v.first),
            ),
          ),
          IconButton(
            tooltip: l10n.comicRetranslate,
            icon: const Icon(Icons.refresh),
            onPressed: busy
                ? null
                : () {
                    final chapter = reader.state.chapter;
                    if (chapter != null) {
                      cubit.translate(chapter, reader.language, book: reader.state.bookUrl, force: true, mode: mode);
                    }
                  },
          ),
          PopupMenuButton<ComicTranslateMode>(
            tooltip: l10n.comicTranslateMode,
            initialValue: mode,
            icon: const Icon(Icons.tune),
            onSelected: (value) => settings.update((s) => s.copyWith(comicTranslateMode: value)),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: ComicTranslateMode.perBubble,
                checked: mode == ComicTranslateMode.perBubble,
                child: Text(l10n.comicTranslateModeBubble),
              ),
              CheckedPopupMenuItem(
                value: ComicTranslateMode.fixed500,
                checked: mode == ComicTranslateMode.fixed500,
                child: Text(l10n.comicTranslateMode500),
              ),
              CheckedPopupMenuItem(
                value: ComicTranslateMode.current,
                checked: mode == ComicTranslateMode.current,
                child: Text(l10n.comicTranslateModeCurrent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomMenu extends StatelessWidget {
  const _BottomMenu({
    required this.position,
    required this.fraction,
    required this.onSeek,
    required this.onChapter,
    required this.onOpenToc,
    required this.onAppearance,
    required this.onComicImageSettings,
  });

  final ValueListenable<ReaderPagePosition> position;
  final double fraction;
  final ValueChanged<double> onSeek;
  final ValueChanged<String> onChapter;
  final VoidCallback onOpenToc;
  final VoidCallback onAppearance;
  final VoidCallback onComicImageSettings;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<ReaderSettingsCubit>();
    final loading = context.select((ReaderCubit c) => c.state.loading);
    final (prevUrl, nextUrl, hasBook) = context.select(
      (ReaderCubit c) => (c.state.chapter?.prevUrl, c.state.chapter?.nextUrl, c.state.bookUrl != null),
    );
    final mode = context.select((ReaderSettingsCubit c) => c.state.mode);
    final dark = context.select((ReaderSettingsCubit c) => c.state.theme.dark);
    final isComic = context.select((ReaderCubit c) => c.state.chapter?.isComic ?? false);
    return _MenuSheet(
      atTop: false,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PaperIconButton(
                    tooltip: context.l10n.previousChapter,
                    icon: Icons.skip_previous,
                    onPressed: loading || prevUrl == null ? null : () => onChapter(prevUrl),
                  ),
                  Expanded(
                    child: _ProgressSlider(mode: mode, position: position, fraction: fraction, onSeek: onSeek),
                  ),
                  PaperIconButton(
                    tooltip: context.l10n.nextChapter,
                    seed: 9,
                    icon: Icons.skip_next,
                    onPressed: loading || nextUrl == null ? null : () => onChapter(nextUrl),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  PaperTile(
                    icon: Icons.list,
                    label: context.l10n.tableOfContents,
                    onPressed: hasBook ? onOpenToc : null,
                  ),
                  if (isComic)
                    PaperTile(
                      seed: 13,
                      icon: Icons.photo_size_select_large,
                      label: context.l10n.comicImageSize,
                      onPressed: onComicImageSettings,
                    )
                  else ...[
                    PaperTile(
                      seed: 13,
                      icon: Icons.text_fields,
                      label: context.l10n.appearance,
                      onPressed: onAppearance,
                    ),
                    PaperTile(
                      seed: 12,
                      icon: mode.icon,
                      label: context.l10n.readerModeName(mode.name),
                      onPressed: settings.nextMode,
                    ),
                  ],
                  PaperTile(
                    seed: 14,
                    icon: dark ? Icons.light_mode : Icons.dark_mode,
                    label: dark ? context.l10n.dayMode : context.l10n.nightMode,
                    onPressed: settings.toggleNight,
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

/// Thanh kéo vị trí: theo trang (trượt / lật) hoặc theo phần trăm (cuộn).
/// Giữ giá trị đang kéo trong chính nó, chỉ thanh này dựng lại khi kéo.
class _ProgressSlider extends StatefulWidget {
  const _ProgressSlider({required this.mode, required this.position, required this.fraction, required this.onSeek});

  final ReaderMode mode;
  final ValueListenable<ReaderPagePosition> position;
  final double fraction;
  final ValueChanged<double> onSeek;

  @override
  State<_ProgressSlider> createState() => _ProgressSliderState();
}

class _ProgressSliderState extends State<_ProgressSlider> {
  late double _fraction = widget.fraction;
  int? _dragPage;

  @override
  Widget build(BuildContext context) {
    if (widget.mode == ReaderMode.scroll) {
      return Slider(
        value: _fraction.clamp(0, 1),
        onChanged: (v) {
          setState(() => _fraction = v);
          widget.onSeek(v);
        },
      );
    }
    return ValueListenableBuilder<ReaderPagePosition>(
      valueListenable: widget.position,
      builder: (context, p, _) {
        if (p.count <= 1) return const SizedBox.shrink();
        final page = (_dragPage ?? p.page).clamp(0, p.count - 1);
        return Slider(
          value: page.toDouble(),
          max: (p.count - 1).toDouble(),
          divisions: p.count - 1,
          label: context.l10n.pageOf(page + 1, p.count),
          onChanged: (v) => setState(() => _dragPage = v.round()),
          onChangeEnd: (v) {
            widget.onSeek(v);
            setState(() => _dragPage = null);
          },
        );
      },
    );
  }
}

/// Tấm giấy của menu trình đọc: nền giấy gạo, mép cắt và dải hồi văn ở cạnh
/// giáp trang sách, bóng nâu đổ lên trang.
class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.atTop, required this.child});

  final bool atTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cut = BorderSide(color: context.paper.cutLine);
    const fret = Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2), child: FretBand(height: 8));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: atTop ? Border(bottom: cut) : Border(top: cut),
        boxShadow: [
          BoxShadow(
            color: context.paper.shadow.withValues(alpha: 0.38),
            blurRadius: 2,
            offset: Offset(1, atTop ? 2 : -1),
          ),
          BoxShadow(
            color: context.paper.shadow.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: Offset(4, atTop ? 8 : -4),
          ),
        ],
      ),
      child: PaperBackground(
        child: Material(
          type: MaterialType.transparency,
          child: Column(mainAxisSize: MainAxisSize.min, children: atTop ? [child, fret] : [fret, child]),
        ),
      ),
    );
  }
}
