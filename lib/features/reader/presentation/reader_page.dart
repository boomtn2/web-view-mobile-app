import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/ads/chapter_ad.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/l10n.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../comic/presentation/comic_image_settings_sheet.dart';
import '../../comic/presentation/comic_review_page.dart';
import '../../comic/presentation/comic_translate_cubit.dart';
import '../../comic/presentation/comic_view.dart';
import '../../source/domain/book.dart';
import '../../translate/data/translator.dart';
import '../../translate/presentation/codex_host_dialog.dart';
import '../../translate/presentation/engine_picker.dart';
import '../../translate/presentation/mirai_dialog.dart';
import '../../translate/presentation/translate_cubit.dart';
import '../../tts/presentation/tts_player.dart';
import '../../tts/presentation/tts_widgets.dart';
import '../data/illustration.dart';
import '../domain/reader_settings.dart';
import 'batch_translation.dart';
import 'chapter_review_page.dart';
import 'chapter_switch.dart';
import 'illustration_page.dart';
import 'reader_cubit.dart';
import 'reader_settings_cubit.dart';
import 'widgets/page_views.dart';
import 'widgets/paginator.dart';
import 'widgets/reader_menu.dart';
import 'widgets/reader_panels.dart';
import 'widgets/reader_style.dart';
import 'widgets/settings_sheet.dart';
import 'widgets/toc_drawer.dart';

/// Đọc truyện: cuộn dọc, trượt ngang hoặc lật trang; toàn màn hình, chạm
/// giữa để hiện menu, chạm hai bên để sang trang. Có dịch (Codex Host / ChatGPT).
///
/// Dữ liệu ở [ReaderCubit] / [TranslateCubit] / [ReaderSettingsCubit]; widget
/// này chỉ giữ trạng thái hiển thị (menu, trang đang xem, kết quả chia trang).
///
/// Hiệu năng: trang này gần như không tự dựng lại. Trang sách nằm trong một
/// [Builder] riêng chỉ lắng nghe dữ liệu nó vẽ; menu, thanh dịch, trình phát…
/// là các widget con tự lắng nghe phần của mình (xem `widgets/`). Lật trang và
/// mở/đóng menu đi qua [ValueNotifier], không `setState` cả màn hình.
class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  ReaderCubit get _reader => context.read<ReaderCubit>();
  TranslateCubit get _translate => context.read<TranslateCubit>();
  ReaderSettingsCubit get _settings => context.read<ReaderSettingsCubit>();
  TtsPlayer get _tts => context.read<TtsPlayer>();
  ComicTranslateCubit get _comic => context.read<ComicTranslateCubit>();

  /// Vị trí hiện tại trong chương (0..1).
  late double _fraction = _reader.state.startFraction;

  /// Menu đang hiện.
  final _menu = ValueNotifier<bool>(false);

  /// Chỗ ngón tay chạm xuống trang sách; null khi không cần theo dõi.
  Offset? _touchDown;

  /// Quãng ngón tay đi được thì coi là vuốt (bằng ngưỡng kéo của Flutter).
  static const _swipeSlop = 18.0;

  // Kết quả chia trang (chế độ trượt / lật), tính lại khi chữ hoặc khung đổi.
  List<TextPage> _pages = const [];
  String? _pagesKey;

  /// Khoá bố cục (chương, chế độ, cỡ chữ, khung…) của [_pages]. Khi chỉ nội
  /// dung đổi (bản dịch dài thêm) thì chia lại trang nhưng giữ trang đang xem.
  String? _layoutKey;

  /// Bản dịch đang được viết thêm: không lưu vị trí đọc (tính trên văn bản
  /// dở dang nên sai), không cho vuốt sang chương sau.
  bool _streaming = false;

  /// Trang đang xem (chế độ trượt / lật).
  int _page = 0;

  /// [_page] và số trang, cho thanh kéo trong menu.
  final _position = ValueNotifier<ReaderPagePosition>((page: 0, count: 0));

  GlobalKey _viewKey = GlobalKey();
  String? _viewFor;

  // Giữ lề lớn nhất từng gặp để ẩn/hiện thanh hệ thống không làm chia lại trang.
  double _topInset = 0;
  double _bottomInset = 0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late TtsState _lastTts;

  @override
  void initState() {
    super.initState();
    _lastTts = _tts.state;
    _applySystemUi();
  }

  @override
  void dispose() {
    _chapterAd.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _menu.dispose();
    _position.dispose();
    super.dispose();
  }

  void _applySystemUi() {
    SystemChrome.setEnabledSystemUIMode(
      _settings.state.fullscreen && !_menu.value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  bool _exiting = false;
  final _chapterSwitch = ChapterSwitch();
  final _chapterAd = ChapterAd();

  void _goTo(String? url, {bool fromEnd = false, bool automatic = false}) {
    if (_exiting) return;
    _chapterSwitch.goTo(
      context,
      url,
      fromEnd: fromEnd,
      beforeNext: automatic
          ? null
          : () {
              if (_tts.state.active || (context.read<AudioBookPlayer?>()?.state.active ?? false)) return null;
              return _chapterAd.onNext();
            },
      onStay: () {
        // Swiping past the boundary leaves PageView on a temporary loading page.
        final view = _viewKey.currentState;
        if (view is SlidePageViewState && _pages.isNotEmpty) view.jumpTo(_page);
      },
    );
  }

  void _onChapterLoaded(ReaderState s) {
    if (_exiting) return;
    _fraction = s.startFraction;
    final automatic = _settings.state.translate;
    final enabled = automatic || s.saved != null;
    _translate.openSaved(s.saved?.text, enabled: enabled);
    _comic.openSaved(s.saved?.comic, enabled: enabled);
    if (automatic && s.saved?.complete != true) _startTranslation(s.chapter!);
  }

  void _cancelTranslation() {
    final text = _translate;
    final comic = _comic;
    final prefetched = _tts.cancelPrefetch(_reader.state.chapter?.url);
    if (!text.running && !comic.state.running && !prefetched) return;
    if (text.running) text.cancel();
    if (comic.state.running) comic.cancel();
    showToast(context, context.l10n.translationCancelled);
  }

  /// Dịch chương đang mở: truyện chữ qua [TranslateCubit], truyện tranh qua
  /// [ComicTranslateCubit] (cần model hỗ trợ ảnh).
  void _startTranslation(ChapterContent chapter, {bool rescan = false}) {
    if (!chapter.isComic) {
      _translate.translate(chapter, _reader.language);
      return;
    }
    if (_settings.state.translateEngine == TranslateEngine.chatgpt) {
      showToast(context, context.l10n.comicNeedsCodex);
      return;
    }
    _comic.translate(
      chapter,
      _reader.language,
      rescan: rescan,
      book: _reader.state.bookUrl,
      mode: _settings.state.comicTranslateMode,
    );
  }

  void _onProgress(double f) {
    _fraction = f;
    if (!_streaming) _reader.reportProgress(f);
  }

  /// Báo trang đang xem cho menu. [later]: đang trong lúc dựng khung hình
  /// (chia trang) thì đợi khung hình xong mới báo.
  void _publishPosition({bool later = false}) {
    void apply() {
      if (mounted) _position.value = (page: _page, count: _pages.length);
    }

    later ? WidgetsBinding.instance.addPostFrameCallback((_) => apply()) : apply();
  }

  // --- Điều khiển -------------------------------------------------------------

  void _setMenu(bool visible) {
    _menu.value = visible;
    _applySystemUi();
  }

  /// Vuốt trang (sang ngang hoặc cuộn) khi menu đang mở thì ẩn menu luôn; cú
  /// vuốt vẫn lật / cuộn trang như thường. Dùng [Listener] nên không giành cử
  /// chỉ với trang sách.
  void _onPointerMove(PointerMoveEvent e) {
    final from = _touchDown;
    if (from == null || !_menu.value) return;
    if ((e.position - from).distance > _swipeSlop) {
      _touchDown = null;
      _setMenu(false);
    }
  }

  void _onTap(TapZone zone) {
    if (_menu.value) return _setMenu(false);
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
    ComicReaderViewState s => s.scrollPage(dir),
    SlidePageViewState s => dir > 0 ? s.next() : s.previous(),
    FlipPageViewState s => dir > 0 ? s.next() : s.previous(),
    _ => null,
  };

  void _seek(double value) => switch (_viewKey.currentState) {
    ScrollReaderViewState s => s.jumpToFraction(value),
    ComicReaderViewState s => s.jumpToFraction(value),
    SlidePageViewState s => s.jumpTo(value.round()),
    FlipPageViewState s => s.jumpTo(value.round()),
    _ => null,
  };

  void _setTranslate(bool on) {
    _translate.setEnabled(on);
    _comic.setEnabled(on);
    _settings.update((s) => s.copyWith(translate: on));
    final chapter = _reader.state.chapter;
    if (on && chapter != null) _startTranslation(chapter);
  }

  void _openComicReview(ChapterContent chapter, {bool dialogue = false}) async {
    await _tts.store.init();
    if (!mounted || _reader.state.chapter != chapter) return;
    _setMenu(false);
    final page = ComicReviewPage(chapter: chapter, language: _reader.language, live: _comic, dialogue: dialogue);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _onMenuAction(ReaderMenuAction action) {
    final reader = _reader.state;
    switch (action) {
      case ReaderMenuAction.batch:
        _setMenu(false);
        showBatchTranslation(context);
      case ReaderMenuAction.illustration:
        _illustrate(_currentParagraph());
      case ReaderMenuAction.review:
        final ch = reader.chapter;
        if (ch == null) return;
        if (ch.isComic) {
          _openComicReview(ch);
          return;
        }
        _openTextReview(ch);
      case ReaderMenuAction.rescan:
        final chapter = reader.chapter;
        if (chapter != null && chapter.isComic && !_comic.state.running) _startTranslation(chapter, rescan: true);
      case ReaderMenuAction.reload:
        _reader.load(progress: _fraction, refresh: true);
      case ReaderMenuAction.web:
        openBrowser(context, url: reader.url, title: reader.chapter?.title ?? _reader.source.name);
      case ReaderMenuAction.book:
        final bookUrl = reader.bookUrl;
        if (bookUrl != null) context.push(Routes.book(bookUrl, title: reader.bookTitle));
      case ReaderMenuAction.prompt:
        _editPrompt();
      case ReaderMenuAction.engine:
        _chooseEngine();
      case ReaderMenuAction.codex:
        _openApiSettings();
      case ReaderMenuAction.panel:
        if (!_translate.state.enabled) _setTranslate(true);
        _translate.setPanelOpen(true);
    }
  }

  // --- Nghe truyện -----------------------------------------------------------

  void _openTextReview(ChapterContent chapter) async {
    await _tts.store.init();
    if (!mounted || _reader.state.chapter != chapter) return;
    _setMenu(false);
    final page = ChapterReviewPage(
      chapter: chapter,
      cover: _reader.coverUrl,
      translation: _translate.state.translated,
      language: _reader.language,
    );
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  /// Đoạn đầu tiên đang hiện trên màn hình (-1 = tiêu đề).
  int _currentParagraph() => switch (_viewKey.currentState) {
    ScrollReaderViewState s => s.firstVisibleParagraph(),
    _ => firstParagraphOfPage(_pages, _page),
  };

  /// Đoạn trình phát đang đọc, nếu nó đang đọc đúng văn bản đang hiện.
  static int? _ttsParagraphFor(TtsState t, ChapterContent chapter, bool showingTranslation) =>
      t.reviewVoice == null && t.active && t.chapterUrl == chapter.url && t.translated == showingTranslation
      ? t.paragraph
      : null;

  /// Chương có file âm thanh: phát từ chương này, hết thì nối tiếp chương sau.
  void _listenAudio(ChapterContent chapter) async {
    await _tts.store.init();
    if (!mounted || _reader.state.chapter != chapter) return;
    await context.read<AudioBookPlayer>().playList(
      tracks: [AudioTrack(title: chapter.title, chapterUrl: chapter.url, audioUrl: chapter.audioUrl)],
      bookUrl: _reader.state.bookUrl ?? chapter.bookUrl,
      bookTitle: _reader.state.bookTitle.isNotEmpty ? _reader.state.bookTitle : chapter.bookTitle,
    );
  }

  /// Nghe chương đang mở từ đoạn [from] (mặc định: chỗ đang đọc).
  void _listen({int? from}) async {
    final chapter = _reader.state.chapter;
    if (chapter == null) return;
    if (chapter.isComic) {
      _openComicReview(chapter, dialogue: true);
      return;
    }
    await _tts.store.init();
    if (!mounted || _reader.state.chapter != chapter) return;
    final translate = _translate.state;
    if (translate.streaming) {
      showToast(context, context.l10n.translatingWaitToListen);
      return;
    }
    final t = _tts.state;
    // Đang nghe đúng chương này mà bấm nút Nghe: chỉ phát / tạm dừng.
    if (from == null &&
        t.reviewVoice == null &&
        t.active &&
        t.chapterUrl == chapter.url &&
        t.translated == translate.showingTranslation) {
      await _tts.toggle();
      return;
    }
    await _tts.start(
      chapter: chapter,
      paragraphs: translate.paragraphsFor(chapter),
      translated: translate.showingTranslation,
      bookUrl: _reader.state.bookUrl,
      bookTitle: _reader.state.bookTitle,
      sourceLanguage: _reader.language,
      fromParagraph: from ?? _currentParagraph(),
    );
  }

  void _illustrate(int index) {
    final chapter = _reader.state.chapter;
    if (chapter == null || chapter.isComic) return;
    _setMenu(false);
    final passage = illustrationExcerpt(_translate.state.paragraphsFor(chapter), index);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IllustrationPage(url: chapter.url, title: chapter.title, passage: passage),
      ),
    );
  }

  void _onParagraphLongPress(int i) {
    if (_menu.value) return _setMenu(false);
    final chapter = _reader.state.chapter;
    if (chapter == null) return;
    final paragraphs = _translate.state.paragraphsFor(chapter);
    final text = i < 0 ? chapter.title : (i < paragraphs.length ? paragraphs[i] : '');
    if (text.trim().isEmpty) return;
    showParagraphActions(
      context,
      text: text,
      onListen: () => _listen(from: i),
      onIllustrate: () => _illustrate(i),
    );
  }

  /// Trình phát đổi đoạn / chương: lật trang hoặc mở chương theo.
  void _followTts(TtsState prev, TtsState t) {
    final chapter = _reader.state.chapter;
    if (t.reviewVoice != null || chapter == null || !t.active) return;
    // Nghe hết chương đang mở và sang chương sau: trình đọc mở theo.
    if (t.chapterUrl != prev.chapterUrl && prev.chapterUrl == chapter.url && t.chapterUrl != null) {
      _goTo(t.chapterUrl, automatic: true);
      return;
    }
    if (_settings.state.mode == ReaderMode.scroll) return; // cuộn: ScrollReaderView tự theo
    final translated = _translate.state.showingTranslation;
    final p = _ttsParagraphFor(t, chapter, translated);
    if (p == null || _pages.isEmpty) return;
    final target = pageOfParagraph(_pages, p);
    if (target == _page) return;
    // Chỉ lật theo khi người dùng đang ở trang có đoạn vừa đọc (không giật khi họ lật xem chỗ khác).
    final before = _ttsParagraphFor(prev, chapter, translated);
    if (before != null && pageOfParagraph(_pages, before) != _page) return;
    switch (_viewKey.currentState) {
      case final SlidePageViewState s when target == _page + 1:
        s.next();
      case final FlipPageViewState s when target == _page + 1:
        s.next();
      case final SlidePageViewState s:
        s.jumpTo(target);
      case final FlipPageViewState s:
        s.jumpTo(target);
    }
  }

  void _openToc() {
    _setMenu(false);
    _reader.loadToc();
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openAppearance() {
    _setMenu(false);
    showReaderSettingsSheet(context);
  }

  Future<void> _editPrompt() async {
    final language = _reader.language;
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
    _startTranslation(chapter);
  }

  Future<void> _chooseEngine() async {
    if (await showEnginePicker(context) && mounted) _retranslateCurrent();
  }

  Future<void> _openApiSettings() async {
    final saved = _settings.state.translateEngine == TranslateEngine.mirai
        ? await showMiraiDialog(context)
        : await showCodexHostDialog(context);
    if (saved == true && mounted && _translate.state.enabled) {
      _translate.reset();
      _retranslateCurrent();
    }
  }

  // --- Giao diện ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Khung ngoài chỉ phụ thuộc màu nền; phần còn lại tự lắng nghe bên trong.
    final theme = context.select((ReaderSettingsCubit c) => c.state.theme);
    return MultiBlocListener(
      listeners: [
        BlocListener<ReaderCubit, ReaderState>(
          listenWhen: (a, b) => !a.loading && b.loading,
          listener: (_, _) => _cancelTranslation(),
        ),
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
      child: PopScope<Object?>(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            _exiting = true;
            _cancelTranslation();
          }
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: theme.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: Scaffold(
            key: _scaffoldKey,
            backgroundColor: theme.background,
            drawer: ReaderTocDrawer(onSelect: _goTo),
            onDrawerChanged: (open) {
              if (open) _reader.loadToc();
            },
            body: Column(
              children: [
                ReaderTopBanners(onListenAudio: _listenAudio),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Listener(
                        onPointerDown: (e) => _touchDown = e.position,
                        onPointerMove: _onPointerMove,
                        onPointerUp: (_) => _touchDown = null,
                        onPointerCancel: (_) => _touchDown = null,
                        child: Builder(builder: _buildContent),
                      ),
                      const ReaderDimOverlay(),
                      ReaderTranslateStatus(onCodexSettings: _openApiSettings, onTurnOff: () => _setTranslate(false)),
                      ComicTranslateStatus(onRetry: _retranslateCurrent, onTurnOff: () => _setTranslate(false)),
                      ValueListenableBuilder<bool>(
                        valueListenable: _menu,
                        builder: (context, open, _) => open
                            ? ReaderMenu(
                                onChapter: _goTo,
                                position: _position,
                                fraction: _fraction,
                                onListen: () {
                                  _setMenu(false);
                                  _listen();
                                },
                                onToggleTranslate: _setTranslate,
                                onAction: _onMenuAction,
                                onSeek: _seek,
                                onOpenToc: _openToc,
                                onAppearance: _openAppearance,
                                onComicImageSettings: () => showComicImageSettingsSheet(context),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const ReaderLoadingOverlay(),
                    ],
                  ),
                ),
                const ReaderPlayerBars(),
                const ReaderChatGptDock(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Trang sách. Dựng lại chỉ khi cài đặt, chương, văn bản (bản dịch) hoặc
  /// đoạn đang nghe đổi — không theo menu, tiến độ dịch hay lật trang.
  Widget _buildContent(BuildContext context) {
    final settings = context.watch<ReaderSettingsCubit>().state;
    final error = context.select((ReaderCubit c) => c.state.error);
    final chapter = context.select((ReaderCubit c) => c.state.chapter);
    final (paragraphs, translated, streaming) = context.select((TranslateCubit c) {
      final t = c.state;
      return (chapter == null ? const <String>[] : t.paragraphsFor(chapter), t.showingTranslation, t.streaming);
    });
    // Chỉ dựng lại khi đoạn / chương đang nghe đổi, không theo từng mẩu câu.
    final ttsParagraph = context.select(
      (TtsPlayer p) => chapter == null ? null : _ttsParagraphFor(p.state, chapter, translated),
    );

    if (error != null) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          child: ErrorView(
            error: error,
            onRetry: () => _reader.load(progress: _fraction),
          ),
        ),
      );
    }
    if (chapter == null) {
      return const SizedBox.shrink();
    }
    if (chapter.isComic) return _buildComic(context, settings, chapter);
    return _buildReader(
      context,
      settings,
      chapter,
      paragraphs: paragraphs,
      translated: translated,
      streaming: streaming,
      ttsParagraph: ttsParagraph,
    );
  }

  /// Truyện tranh: luôn cuộn dọc, không chia trang.
  Widget _buildComic(BuildContext context, ReaderSettings s, ChapterContent chapter) {
    _streaming = false;
    final padding = MediaQuery.paddingOf(context);
    _topInset = math.max(_topInset, padding.top);
    _bottomInset = math.max(_bottomInset, padding.bottom);
    final viewFor = '${chapter.url}|comic';
    if (viewFor != _viewFor) {
      _viewFor = viewFor;
      _viewKey = GlobalKey();
    }
    return ComicReaderView(
      key: _viewKey,
      images: chapter.images,
      referer: chapter.url,
      theme: s.theme,
      imageMode: s.comicImageMode,
      imageScale: s.comicImageScale,
      initialFraction: _fraction >= 0.999 ? 0 : _fraction,
      padding: EdgeInsets.only(top: _topInset, bottom: _bottomInset),
      onProgress: _onProgress,
      onTap: _onTap,
      onPrevChapter: chapter.prevUrl == null ? null : () => _goTo(chapter.prevUrl),
      onNextChapter: chapter.nextUrl == null ? null : () => _goTo(chapter.nextUrl),
    );
  }

  Widget _buildReader(
    BuildContext context,
    ReaderSettings s,
    ChapterContent chapter, {
    required List<String> paragraphs,
    required bool translated,
    required bool streaming,
    required int? ttsParagraph,
  }) {
    _streaming = streaming;
    final padding = MediaQuery.paddingOf(context);
    _topInset = math.max(_topInset, padding.top);
    _bottomInset = math.max(_bottomInset, padding.bottom);
    final insets = EdgeInsets.only(top: _topInset + 16, bottom: _bottomInset + 8);

    // Chỉ dựng lại view khi đổi chương / chế độ / giữa bản gốc và bản dịch.
    // Bản dịch dài thêm thì giữ nguyên view để chỗ đang đọc đứng yên.
    final viewFor = '${chapter.url}|${s.mode}|${translated ? 'tr' : 'orig'}';
    if (viewFor != _viewFor) {
      // Mới chuyển sang bản dịch dở: đọc từ đầu (vị trí cũ tính theo bản gốc).
      if (_viewFor != null && streaming) _fraction = 0;
      _viewFor = viewFor;
      _viewKey = GlobalKey();
    }
    void next() => _goTo(chapter.nextUrl);
    void prev() => _goTo(chapter.prevUrl, fromEnd: s.mode != ReaderMode.scroll);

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
        onPrevChapter: chapter.prevUrl == null ? null : () => _goTo(chapter.prevUrl),
        onNextChapter: chapter.nextUrl == null ? null : next,
        streaming: streaming,
        highlightParagraph: ttsParagraph,
        onLongPressParagraph: streaming ? null : _onParagraphLongPress,
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final scaler = MediaQuery.textScalerOf(context);
        final geometry = PageGeometry(
          padding: EdgeInsets.fromLTRB(s.horizontalPadding, insets.top, s.horizontalPadding, insets.bottom),
          // Dòng trạng thái chữ 12: cao theo cỡ chữ hệ thống để không bị cắt.
          footerHeight: math.max(28, scaler.scale(12) * 1.4 + 10),
        );
        final layout = PageLayout(
          body: s.bodyStyle(),
          title: s.titleStyle(),
          align: s.textAlign,
          paragraphSpacing: s.paragraphSpacing,
          titleSpacing: 24,
          scaler: scaler,
        );
        // Lề (thanh hệ thống hiện ra) và cỡ chữ hệ thống đổi thì chia lại trang, nếu không chữ sẽ tràn.
        final layoutKey = '$viewFor|${s.layoutKey}|$size|${geometry.padding}|${layout.scaler}';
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
          _publishPosition(later: true);
        }
        final pages = _pages;
        final footerSuffix = streaming
            ? '+ · ${context.l10n.translatingShort}'
            : translated
            ? ' · ${context.l10n.translationShort}'
            : '';

        Widget item(BuildContext context, int i) => ReaderPageView(
          page: pages[i],
          layout: layout,
          geometry: geometry,
          theme: s.theme,
          footerLeft: chapter.title,
          footerRight: '${i + 1}/${pages.length}$footerSuffix',
          highlightParagraph: ttsParagraph,
        );

        // Lật trang chỉ cập nhật vị trí, không dựng lại màn hình.
        void changed(int i) {
          _page = i;
          _publishPosition();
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
                edgeBuilder: (context, atEnd) => ChapterEdgePage(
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
}
