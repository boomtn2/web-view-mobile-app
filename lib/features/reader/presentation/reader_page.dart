import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../audiobook/presentation/audio_book_widgets.dart';
import '../../library/presentation/library_cubit.dart';
import '../../source/domain/book.dart';
import '../../translate/data/translator.dart';
import '../../translate/presentation/chatgpt_panel.dart';
import '../../translate/presentation/codex_host_dialog.dart';
import '../../translate/presentation/translate_cubit.dart';
import '../../tts/presentation/tts_player.dart';
import '../../tts/presentation/tts_widgets.dart';
import '../domain/reader_settings.dart';
import 'reader_cubit.dart';
import 'reader_settings_cubit.dart';
import 'widgets/page_views.dart';
import 'widgets/paginator.dart';
import 'widgets/reader_style.dart';
import 'widgets/settings_sheet.dart';
import '../../../l10n/l10n.dart';

/// Đọc truyện: cuộn dọc, trượt ngang hoặc lật trang; toàn màn hình, chạm
/// giữa để hiện menu, chạm hai bên để sang trang. Có dịch (Codex Host / ChatGPT).
///
/// Dữ liệu ở [ReaderCubit] / [TranslateCubit] / [ReaderSettingsCubit]; widget
/// này chỉ giữ trạng thái hiển thị (menu, trang đang xem, kết quả chia trang).
class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  ReaderCubit get _reader => context.read<ReaderCubit>();
  TranslateCubit get _translate => context.read<TranslateCubit>();
  ReaderSettingsCubit get _settings => context.read<ReaderSettingsCubit>();

  /// Vị trí hiện tại trong chương (0..1).
  late double _fraction = _reader.state.startFraction;
  bool _menu = false;

  // Kết quả chia trang (chế độ trượt / lật), tính lại khi chữ hoặc khung đổi.
  List<TextPage> _pages = const [];
  String? _pagesKey;

  /// Khoá bố cục (chương, chế độ, cỡ chữ, khung…) của [_pages]. Khi chỉ nội
  /// dung đổi (bản dịch dài thêm) thì chia lại trang nhưng giữ trang đang xem.
  String? _layoutKey;

  /// Bản dịch đang được viết thêm: không lưu vị trí đọc (tính trên văn bản
  /// dở dang nên sai), không cho vuốt sang chương sau.
  bool _streaming = false;
  int _page = 0;
  GlobalKey _viewKey = GlobalKey();
  String? _viewFor;

  // Giữ lề lớn nhất từng gặp để ẩn/hiện thanh hệ thống không làm chia lại trang.
  double _topInset = 0;
  double _bottomInset = 0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _lastTts = _tts.state;
    _applySystemUi();
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _applySystemUi() {
    SystemChrome.setEnabledSystemUIMode(
      _settings.state.fullscreen && !_menu ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  void _onChapterLoaded(ReaderState s) {
    _fraction = s.startFraction;
    _translate.reset();
    if (_translate.state.enabled) _translate.translate(s.chapter!, _reader.source.language);
  }

  void _onProgress(double f) {
    _fraction = f;
    if (!_streaming) _reader.reportProgress(f);
  }

  // --- Điều khiển -------------------------------------------------------------

  void _setMenu(bool visible) {
    setState(() => _menu = visible);
    _applySystemUi();
  }

  void _onTap(TapZone zone) {
    if (_menu) return _setMenu(false);
    switch (zone) {
      case TapZone.menu:
        _setMenu(true);
      case TapZone.next:
        _turn(1);
      case TapZone.previous:
        _turn(-1);
    }
  }

  void _turn(int dir) => switch (_viewKey.currentState) {
    ScrollReaderViewState s => s.scrollPage(dir),
    SlidePageViewState s => dir > 0 ? s.next() : s.previous(),
    FlipPageViewState s => dir > 0 ? s.next() : s.previous(),
    _ => null,
  };

  void _seek(double value) => switch (_viewKey.currentState) {
    ScrollReaderViewState s => s.jumpToFraction(value),
    SlidePageViewState s => s.jumpTo(value.round()),
    FlipPageViewState s => s.jumpTo(value.round()),
    _ => null,
  };

  void _setTranslate(bool on) {
    _translate.setEnabled(on);
    _settings.update((s) => s.copyWith(translate: on));
    final chapter = _reader.state.chapter;
    if (on && chapter != null) _translate.translate(chapter, _reader.source.language);
  }

  // --- Nghe truyện -----------------------------------------------------------

  TtsPlayer get _tts => context.read<TtsPlayer>();
  late TtsState _lastTts;

  /// Đoạn đầu tiên đang hiện trên màn hình (-1 = tiêu đề).
  int _currentParagraph() => switch (_viewKey.currentState) {
    ScrollReaderViewState s => s.firstVisibleParagraph(),
    _ => firstParagraphOfPage(_pages, _page),
  };

  /// Đoạn trình phát đang đọc, nếu nó đang đọc đúng văn bản đang hiện.
  int? _ttsParagraphFor(TtsState t, ChapterContent chapter, TranslateState translate) =>
      t.active && t.chapterUrl == chapter.url && t.translated == translate.showingTranslation ? t.paragraph : null;

  /// Chương có file âm thanh: phát từ chương này, hết thì nối tiếp chương sau.
  void _listenAudio(ChapterContent chapter) {
    context.read<AudioBookPlayer>().playList(
      tracks: [AudioTrack(title: chapter.title, chapterUrl: chapter.url, audioUrl: chapter.audioUrl)],
      bookUrl: _reader.state.bookUrl ?? chapter.bookUrl,
      bookTitle: _reader.state.bookTitle.isNotEmpty ? _reader.state.bookTitle : chapter.bookTitle,
    );
  }

  /// Nghe chương đang mở từ đoạn [from] (mặc định: chỗ đang đọc).
  void _listen({int? from}) {
    final chapter = _reader.state.chapter;
    if (chapter == null) return;
    final translate = _translate.state;
    if (translate.streaming) {
      showToast(context, context.l10n.translatingWaitToListen);
      return;
    }
    final t = _tts.state;
    // Đang nghe đúng chương này mà bấm nút Nghe: chỉ phát / tạm dừng.
    if (from == null && t.active && t.chapterUrl == chapter.url && t.translated == translate.showingTranslation) {
      _tts.toggle();
      return;
    }
    _tts.start(
      chapter: chapter,
      paragraphs: translate.paragraphsFor(chapter),
      translated: translate.showingTranslation,
      bookUrl: _reader.state.bookUrl,
      bookTitle: _reader.state.bookTitle,
      sourceLanguage: _reader.source.language,
      fromParagraph: from ?? _currentParagraph(),
    );
  }

  void _onParagraphLongPress(int i) {
    final chapter = _reader.state.chapter;
    if (chapter == null) return;
    final paragraphs = _translate.state.paragraphsFor(chapter);
    final text = i < 0 ? chapter.title : (i < paragraphs.length ? paragraphs[i] : '');
    if (text.trim().isEmpty) return;
    showParagraphActions(
      context,
      text: text,
      onListen: () => _listen(from: i),
    );
  }

  /// Trình phát đổi đoạn / chương: lật trang hoặc mở chương theo.
  void _followTts(TtsState prev, TtsState t) {
    final chapter = _reader.state.chapter;
    if (chapter == null || !t.active) return;
    // Nghe hết chương đang mở và sang chương sau: trình đọc mở theo.
    if (t.chapterUrl != prev.chapterUrl && prev.chapterUrl == chapter.url && t.chapterUrl != null) {
      _fraction = 0;
      _reader.goTo(t.chapterUrl);
      return;
    }
    if (_settings.state.mode == ReaderMode.scroll) return; // cuộn: ScrollReaderView tự theo
    final p = _ttsParagraphFor(t, chapter, _translate.state);
    if (p == null || _pages.isEmpty) return;
    final target = pageOfParagraph(_pages, p);
    if (target == _page) return;
    // Chỉ lật theo khi người dùng đang ở trang có đoạn vừa đọc (không giật khi họ lật xem chỗ khác).
    final before = _ttsParagraphFor(prev, chapter, _translate.state);
    if (before != null && pageOfParagraph(_pages, before) != _page) return;
    switch (_viewKey.currentState) {
      case SlidePageViewState s when target == _page + 1:
        s.next();
      case FlipPageViewState s when target == _page + 1:
        s.next();
      case SlidePageViewState s:
        s.jumpTo(target);
      case FlipPageViewState s:
        s.jumpTo(target);
    }
  }

  void _openToc() {
    _setMenu(false);
    _reader.loadToc();
    _scaffoldKey.currentState?.openDrawer();
  }

  Future<void> _editPrompt() async {
    final language = _reader.source.language;
    final result = await askText(
      context,
      title: context.l10n.translatePrompt,
      initial: TranslatePrompts.forLanguage(language),
      maxLines: 10,
    );
    if (result != null) TranslatePrompts.prompts[language] = result;
  }

  /// Dịch lại chương đang mở bằng máy dịch vừa chọn / cấu hình mới.
  void _retranslateCurrent() {
    final chapter = _reader.state.chapter;
    if (chapter == null) return;
    if (!_translate.state.enabled) return _setTranslate(true);
    _translate.translate(chapter, _reader.source.language);
  }

  Future<void> _chooseEngine() async {
    final current = _settings.state.translateEngine;
    final picked = await showDialog<TranslateEngine>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(context.l10n.translateEngine),
        children: [
          for (final e in TranslateEngine.values)
            ListTile(
              leading: Icon(e == current ? Icons.radio_button_checked : Icons.radio_button_unchecked),
              title: Text(e.label),
              subtitle: Text(switch (e) {
                TranslateEngine.codex => context.l10n.engineCodexDesc,
                TranslateEngine.chatgpt => context.l10n.engineChatgptDesc,
              }),
              onTap: () => Navigator.pop(c, e),
            ),
        ],
      ),
    );
    if (picked == null || picked == current || !mounted) return;
    _settings.update((s) => s.copyWith(translateEngine: picked));
    if (picked == TranslateEngine.codex) await _openCodexSettings(retranslate: false);
    _retranslateCurrent();
  }

  Future<void> _openCodexSettings({bool retranslate = true}) async {
    final saved = await showCodexHostDialog(context);
    if (saved == true && retranslate && mounted && _translate.state.enabled) {
      _translate.reset();
      _retranslateCurrent();
    }
  }

  // --- Giao diện ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<ReaderSettingsCubit>().state;
    final reader = context.watch<ReaderCubit>().state;
    final translate = context.watch<TranslateCubit>().state;
    // Chỉ dựng lại khi đoạn / chương đang nghe đổi, không theo từng mẩu câu.
    final ttsHighlight = context.select(
      (TtsPlayer p) => reader.chapter == null ? null : _ttsParagraphFor(p.state, reader.chapter!, translate),
    );
    final ttsActive = context.select((TtsPlayer p) => p.state.active);
    final audioActive = context.select((AudioBookPlayer p) => p.state.active);
    final theme = settings.theme;
    final chapter = reader.chapter;

    final Widget content;
    if (reader.error != null) {
      content = ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          child: ErrorView(
            error: reader.error!,
            onRetry: () => _reader.load(progress: _fraction),
          ),
        ),
      );
    } else if (chapter != null) {
      content = _buildReader(settings, chapter, translate, ttsHighlight);
    } else {
      content = Center(child: CircularProgressIndicator(color: theme.secondaryText));
    }

    return MultiBlocListener(
      listeners: [
        BlocListener<ReaderCubit, ReaderState>(
          listenWhen: (a, b) => b.chapter != null && !identical(a.chapter, b.chapter),
          listener: (_, s) => _onChapterLoaded(s),
        ),
        BlocListener<ReaderSettingsCubit, ReaderSettings>(
          listenWhen: (a, b) => a.fullscreen != b.fullscreen,
          listener: (_, _) => _applySystemUi(),
        ),
        BlocListener<TtsPlayer, TtsState>(
          listenWhen: (a, b) => a.paragraph != b.paragraph || a.chapterUrl != b.chapterUrl,
          listener: (_, t) {
            final prev = _lastTts;
            _lastTts = t;
            // Sau khung hình: trang đã chia lại theo đoạn tô sáng mới.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _followTts(prev, t);
            });
          },
        ),
      ],
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: theme.background,
          drawer: _TocDrawer(onSelect: _reader.goTo),
          onDrawerChanged: (open) {
            if (open) _reader.loadToc();
          },
          body: Column(
            children: [
              if (translate.enabled && chapter != null)
                SafeArea(
                  bottom: false,
                  child: _TranslateBar(chapter: chapter, onCodexSettings: _openCodexSettings),
                ),
              if (chapter?.audioUrl != null && !audioActive)
                SafeArea(bottom: false, child: _AudioBanner(onListen: () => _listenAudio(chapter!))),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    content,
                    if (settings.dim > 0)
                      IgnorePointer(
                        child: ColoredBox(color: Colors.black.withValues(alpha: settings.dim)),
                      ),
                    if (reader.loading && chapter != null)
                      const Align(
                        alignment: Alignment.topCenter,
                        child: SafeArea(child: LinearProgressIndicator(minHeight: 2)),
                      ),
                    if (_menu) ..._buildMenu(settings, reader, translate),
                  ],
                ),
              ),
              if (audioActive)
                const SafeArea(
                  top: false,
                  child: Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 6), child: AudioBookBar()),
                ),
              if (ttsActive)
                SafeArea(
                  top: false,
                  child: const Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 6), child: TtsPlayerBar()),
                ),
              if (translate.enabled && settings.translateEngine == TranslateEngine.chatgpt)
                _ChatGptDock(open: translate.panelOpen),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReader(ReaderSettings s, ChapterContent chapter, TranslateState translate, int? ttsParagraph) {
    final paragraphs = translate.paragraphsFor(chapter);
    final streaming = translate.streaming;
    _streaming = streaming;
    final mq = MediaQuery.of(context);
    _topInset = math.max(_topInset, mq.padding.top);
    _bottomInset = math.max(_bottomInset, mq.padding.bottom);
    final insets = EdgeInsets.only(top: _topInset + 16, bottom: _bottomInset + 8);

    // Chỉ dựng lại view khi đổi chương / chế độ / giữa bản gốc và bản dịch.
    // Bản dịch dài thêm thì giữ nguyên view để chỗ đang đọc đứng yên.
    final viewFor = '${chapter.url}|${s.mode}|${translate.showingTranslation ? 'tr' : 'orig'}';
    if (viewFor != _viewFor) {
      // Mới chuyển sang bản dịch dở: đọc từ đầu (vị trí cũ tính theo bản gốc).
      if (_viewFor != null && streaming) _fraction = 0;
      _viewFor = viewFor;
      _viewKey = GlobalKey();
    }
    void next() => _reader.goTo(chapter.nextUrl);
    void prev() => _reader.goTo(chapter.prevUrl, fromEnd: s.mode != ReaderMode.scroll);

    if (s.mode == ReaderMode.scroll) {
      return ScrollReaderView(
        key: _viewKey,
        title: chapter.title,
        paragraphs: paragraphs,
        settings: s,
        initialFraction: _fraction >= 0.999 ? 0 : _fraction,
        padding: insets,
        onProgress: _onProgress,
        onTap: _onTap,
        onPrevChapter: chapter.prevUrl == null ? null : () => _reader.goTo(chapter.prevUrl),
        onNextChapter: chapter.nextUrl == null ? null : next,
        streaming: streaming,
        highlightParagraph: ttsParagraph,
        onLongPressParagraph: streaming ? null : _onParagraphLongPress,
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final geometry = PageGeometry(
          padding: EdgeInsets.fromLTRB(s.horizontalPadding, insets.top, s.horizontalPadding, insets.bottom),
        );
        final layout = PageLayout(
          body: s.bodyStyle(),
          title: s.titleStyle(),
          align: s.textAlign,
          paragraphSpacing: s.paragraphSpacing,
          titleSpacing: 24,
          scaler: MediaQuery.textScalerOf(context),
        );
        final layoutKey = '$viewFor|${s.layoutKey}|$size';
        final key = '$layoutKey|${identityHashCode(paragraphs)}';
        if (key != _pagesKey) {
          final area = geometry.contentSize(size);
          _pages = paginate(
            title: chapter.title,
            paragraphs: [for (final p in paragraphs) s.paragraphText(p)],
            width: area.width,
            height: area.height - 4, // chừa sai số làm tròn khi vẽ
            layout: layout,
          );
          _pagesKey = key;
          if (layoutKey != _layoutKey) {
            _layoutKey = layoutKey;
            _page = pageForFraction(_pages, _fraction);
            _viewKey = GlobalKey();
          } else {
            // Chỉ thêm chữ: các trang trước không đổi, giữ trang đang xem.
            _page = _page.clamp(0, math.max(0, _pages.length - 1));
          }
        }
        final pages = _pages;

        Widget item(BuildContext context, int i) => ReaderPageView(
          page: pages[i],
          layout: layout,
          geometry: geometry,
          theme: s.theme,
          footerLeft: chapter.title,
          footerRight: streaming
              ? '${i + 1}/${pages.length}+ · ${context.l10n.translatingShort}'
              : '${i + 1}/${pages.length}',
          highlightParagraph: ttsParagraph,
        );
        void changed(int i) {
          setState(() => _page = i);
          _onProgress(pages[i].startFraction);
        }

        // Đang dịch: trang cuối là chữ đang viết, không vuốt sang chương sau.
        final onPastEnd = chapter.nextUrl == null || streaming ? null : next;
        final onBeforeStart = chapter.prevUrl == null ? null : prev;
        final Widget view = s.mode == ReaderMode.flip
            ? FlipPageView(
                key: _viewKey,
                itemCount: pages.length,
                itemBuilder: item,
                initialIndex: _page,
                onPageChanged: changed,
                onPastEnd: onPastEnd,
                onBeforeStart: onBeforeStart,
              )
            : SlidePageView(
                key: _viewKey,
                itemCount: pages.length,
                itemBuilder: item,
                initialIndex: _page,
                onPageChanged: changed,
                onPastEnd: onPastEnd,
                onBeforeStart: onBeforeStart,
                edgeBuilder: (_, atEnd) => ChapterEdgePage(
                  theme: s.theme,
                  label: atEnd ? context.l10n.openingNextChapter : context.l10n.openingPrevChapter,
                ),
              );
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (d) => _onTap(s.tapToTurn ? tapZoneFor(d.localPosition, size, vertical: false) : TapZone.menu),
          // Nhấn giữ trang: nghe từ đoạn đầu của trang.
          onLongPress: streaming ? null : () => _onParagraphLongPress(firstParagraphOfPage(pages, _page)),
          child: view,
        );
      },
    );
  }

  List<Widget> _buildMenu(ReaderSettings s, ReaderState reader, TranslateState translate) {
    final textTheme = Theme.of(context).textTheme;
    final chapter = reader.chapter;
    final bookUrl = reader.bookUrl;
    final paged = s.mode != ReaderMode.scroll && _pages.length > 1;
    return [
      // Chạm ra ngoài menu để ẩn.
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _setMenu(false)),
      Align(
        alignment: Alignment.topCenter,
        child: _MenuSheet(
          atTop: true,
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                const BackButton(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        reader.bookTitle.isEmpty ? context.l10n.readerTitle : reader.bookTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      if (chapter != null)
                        Text(chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.listen,
                  icon: const Icon(Icons.headphones_outlined),
                  onPressed: () {
                    _setMenu(false);
                    _listen();
                  },
                ),
                IconButton(
                  tooltip: translate.enabled
                      ? context.l10n.translateOff
                      : context.l10n.translateWith(s.translateEngine.label),
                  isSelected: translate.enabled,
                  icon: const Icon(Icons.translate),
                  selectedIcon: const Icon(Icons.g_translate),
                  onPressed: () => _setTranslate(!translate.enabled),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    switch (v) {
                      case 'reload':
                        _reader.load(progress: _fraction, refresh: true);
                      case 'web':
                        openBrowser(context, url: reader.url, title: chapter?.title ?? _reader.source.name);
                      case 'book':
                        context.push(Routes.book(bookUrl!, title: reader.bookTitle));
                      case 'prompt':
                        _editPrompt();
                      case 'engine':
                        _chooseEngine();
                      case 'codex':
                        _openCodexSettings();
                      case 'panel':
                        if (!translate.enabled) _setTranslate(true);
                        _translate.setPanelOpen(true);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'reload', child: Text(context.l10n.reloadChapter)),
                    PopupMenuItem(value: 'web', child: Text(context.l10n.openWebsite)),
                    if (bookUrl != null) PopupMenuItem(value: 'book', child: Text(context.l10n.bookInfo)),
                    PopupMenuItem(value: 'prompt', child: Text(context.l10n.editTranslatePrompt)),
                    PopupMenuItem(
                      value: 'engine',
                      child: Text(context.l10n.translateEngineValue(s.translateEngine.label)),
                    ),
                    if (s.translateEngine == TranslateEngine.codex)
                      PopupMenuItem(value: 'codex', child: Text(context.l10n.codexSettings)),
                    if (s.translateEngine == TranslateEngine.chatgpt)
                      PopupMenuItem(value: 'panel', child: Text(context.l10n.openChatgptLogin)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: _MenuSheet(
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
                        onPressed: chapter?.prevUrl == null ? null : () => _reader.goTo(chapter!.prevUrl),
                      ),
                      Expanded(
                        child: paged
                            ? Slider(
                                value: _page.clamp(0, _pages.length - 1).toDouble(),
                                max: (_pages.length - 1).toDouble(),
                                divisions: _pages.length - 1,
                                label: context.l10n.pageOf(_page + 1, _pages.length),
                                onChanged: (v) => setState(() => _page = v.round()),
                                onChangeEnd: _seek,
                              )
                            : s.mode == ReaderMode.scroll
                            ? Slider(
                                value: _fraction.clamp(0, 1),
                                onChanged: (v) {
                                  setState(() => _fraction = v);
                                  _seek(v);
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                      PaperIconButton(
                        tooltip: context.l10n.nextChapter,
                        seed: 9,
                        icon: Icons.skip_next,
                        onPressed: chapter?.nextUrl == null ? null : () => _reader.goTo(chapter!.nextUrl),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      PaperTile(
                        icon: Icons.list,
                        label: context.l10n.tableOfContents,
                        onPressed: bookUrl == null ? null : _openToc,
                      ),
                      PaperTile(
                        seed: 13,
                        icon: Icons.text_fields,
                        label: context.l10n.appearance,
                        onPressed: () {
                          _setMenu(false);
                          showReaderSettingsSheet(context);
                        },
                      ),
                      PaperTile(
                        seed: 12,
                        icon: s.mode.icon,
                        label: context.l10n.readerModeName(s.mode.name),
                        onPressed: _settings.nextMode,
                      ),
                      PaperTile(
                        seed: 14,
                        icon: s.theme.dark ? Icons.light_mode : Icons.dark_mode,
                        label: s.theme.dark ? context.l10n.dayMode : context.l10n.nightMode,
                        onPressed: _settings.toggleNight,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// Mục lục trong trình đọc: chương đang đọc đậm, chương đã đọc mờ.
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

class _TocDrawer extends StatelessWidget {
  const _TocDrawer({required this.onSelect});

  final void Function(String url) onSelect;

  @override
  Widget build(BuildContext context) {
    final reader = context.watch<ReaderCubit>().state;
    final book = reader.bookUrl == null ? null : context.select((LibraryCubit c) => c.state.book(reader.bookUrl!));
    final toc = reader.toc;
    final Widget body;
    if (reader.tocLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (toc == null || toc.index.chapters.isEmpty) {
      body = Center(child: Text(context.l10n.noToc));
    } else {
      final chapters = toc.index.chapters;
      final current = chapters.indexWhere((c) => c.url == reader.url);
      const extent = 48.0;
      final scheme = Theme.of(context).colorScheme;
      body = ListView.builder(
        controller: ScrollController(initialScrollOffset: math.max(0, current * extent - 200)),
        itemExtent: extent,
        itemCount: chapters.length,
        itemBuilder: (context, i) {
          final c = chapters[i];
          final isCurrent = i == current;
          final read = book?.read.contains(c.url) ?? false;
          return ListTile(
            dense: true,
            selected: isCurrent,
            title: Text(
              c.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: !isCurrent && read ? scheme.onSurfaceVariant.withValues(alpha: 0.6) : null,
                fontWeight: isCurrent ? FontWeight.bold : null,
              ),
            ),
            trailing: (book?.downloaded.contains(c.url) ?? false) ? const Icon(Icons.download_done, size: 16) : null,
            onTap: () {
              Navigator.of(context).pop();
              onSelect(c.url);
            },
          );
        },
      );
    }
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                reader.bookTitle.isEmpty ? context.l10n.tableOfContents : reader.bookTitle,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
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
      status = Text(state.error.toString(), style: TextStyle(color: theme.colorScheme.error));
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
            child: Row(
              children: [
                Expanded(child: status),
                ...actions,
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

/// Khung WebView ChatGPT ở đáy màn hình. Luôn nằm trong cây widget khi bật
/// dịch; thu gọn còn 1px để trang vẫn chạy.
class _ChatGptDock extends StatelessWidget {
  const _ChatGptDock({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => Column(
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

/// Tấm giấy của menu trình đọc: nền giấy gạo, mép cắt và dải hồi văn ở cạnh
/// giáp trang sách, bóng nâu đổ lên trang.
class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.atTop, required this.child});

  final bool atTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const cut = BorderSide(color: Color(0xD94A2618));
    const fret = Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2), child: FretBand(height: 8));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: atTop ? const Border(bottom: cut) : const Border(top: cut),
        boxShadow: [
          BoxShadow(color: Paper.shadow.withValues(alpha: 0.38), blurRadius: 2, offset: Offset(1, atTop ? 2 : -1)),
          BoxShadow(color: Paper.shadow.withValues(alpha: 0.22), blurRadius: 14, offset: Offset(4, atTop ? 8 : -4)),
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
