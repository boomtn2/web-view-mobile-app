import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/network_status.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../../translate/data/api_translator.dart';
import '../../translate/data/mirai_activity.dart';
import '../../translate/data/mirai_translator.dart';
import '../../translate/data/translator.dart';
import '../data/comic_archive.dart';
import '../data/comic_translator.dart';
import '../domain/comic_text.dart';
import '../domain/comic_translate_mode.dart';

@immutable
class ComicTranslateState {
  const ComicTranslateState({
    this.enabled = false,
    this.showOriginal = false,
    this.chapterUrl,
    this.pages = const {},
    this.scanned = 0,
    this.retranslated,
    this.total = 0,
    this.running = false,
    this.error,
  });

  final bool enabled;

  /// Tạm xem bản gốc (không phủ bản dịch).
  final bool showOriginal;
  final String? chapterUrl;

  /// Chữ đọc được (và bản dịch) theo URL ảnh.
  final Map<String, ComicPageText> pages;

  /// Số trang đã OCR / tổng số trang.
  final int scanned;
  final int? retranslated;
  final int total;
  final bool running;
  final Object? error;

  int get bubbleCount => pages.values.fold(0, (n, p) => n + p.bubbles.length);
  int get translatedCount => pages.values.fold(0, (n, p) => n + p.bubbles.where((b) => b.translation != null).length);

  bool get showTranslation => enabled && !showOriginal;

  ComicTranslateState copyWith({
    bool? enabled,
    bool? showOriginal,
    String? chapterUrl,
    Map<String, ComicPageText>? pages,
    int? scanned,
    int? retranslated,
    int? total,
    bool? running,
    Object? error,
    bool clearError = false,
  }) => ComicTranslateState(
    enabled: enabled ?? this.enabled,
    showOriginal: showOriginal ?? this.showOriginal,
    chapterUrl: chapterUrl ?? this.chapterUrl,
    pages: pages ?? this.pages,
    scanned: scanned ?? this.scanned,
    retranslated: retranslated ?? this.retranslated,
    total: total ?? this.total,
    running: running ?? this.running,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Dịch chương truyện tranh: OCR từng trang theo thứ tự đọc, song song đó gửi
/// các lượt dịch (lượt đầu nhỏ để trang đầu có bản dịch nhanh). Bản dịch hiện
/// dần lên từng khung khi Codex viết tới.
class ComicTranslateCubit extends Cubit<ComicTranslateState> {
  ComicTranslateCubit(this._translator, {this.api, bool enabled = false, NetworkCubit? network})
    : _network = network,
      super(ComicTranslateState(enabled: enabled)) {
    _networkSub = network?.stream.listen(_onNetwork);
  }

  ComicTranslateCubit.offline(ComicArchive archive)
    : _language = archive.language,
      _network = null,
      api = null,
      _translator = ComicTranslator.instance,
      super(ComicTranslateState(enabled: true, chapterUrl: archive.chapter.url, pages: archive.pages));

  String? _language;
  final ComicTranslator _translator;
  final ApiTranslator Function()? api;
  final NetworkCubit? _network;
  StreamSubscription<NetworkState>? _networkSub;

  /// Tăng mỗi lần bắt đầu / huỷ: lượt cũ thấy khác số thì tự dừng.
  int _gen = 0;
  final mirai = MiraiActivity();
  void Function()? _wake;
  ({ChapterContent chapter, String language, String? book, bool force, bool rescan, ComicTranslateMode mode})? _active;
  ({ChapterContent chapter, String language, String? book, bool force, bool rescan, ComicTranslateMode mode})?
  _resumeNetwork;
  void _invalidate() {
    mirai.reset();
    _gen++;
    _wake?.call();
    _wake = null;
  }

  ComicTranslateCubit fork() => ComicTranslateCubit(_translator, api: api, enabled: true, network: _network);

  void openSaved(ComicArchive? archive, {required bool enabled}) {
    _invalidate();
    _language = archive?.language;
    emit(
      ComicTranslateState(
        enabled: enabled,
        chapterUrl: archive?.chapter.url,
        pages: archive?.pages ?? const {},
        scanned: archive?.pages.length ?? 0,
        total: archive?.chapter.images.length ?? 0,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _networkSub?.cancel();
    _invalidate();
    mirai.dispose();
    return super.close();
  }

  void setEnabled(bool on) {
    if (!on) {
      _active = null;
      _resumeNetwork = null;
      _invalidate();
    }
    emit(state.copyWith(enabled: on, running: on && state.running));
  }

  void setShowOriginal(bool v) => emit(state.copyWith(showOriginal: v));

  void cancel() {
    _active = null;
    _resumeNetwork = null;
    _invalidate();
    emit(state.copyWith(running: false, error: TranslateException(tr.translationCancelled)));
  }

  /// Bỏ kết quả của chương cũ (mở chương khác).
  void reset() {
    _active = null;
    _resumeNetwork = null;
    _invalidate();
    emit(ComicTranslateState(enabled: state.enabled, showOriginal: state.showOriginal));
  }

  /// Dịch [chapter] ([language]: ngôn ngữ gốc của nguồn). [book]: khoá bảng tên riêng.
  /// [force] chỉ dịch lại từ chữ đã lưu. [rescan] quét OCR mới và dịch lại.
  Future<void> translate(
    ChapterContent chapter,
    String language, {
    String? book,
    bool force = false,
    bool rescan = false,
    ComicTranslateMode mode = ComicTranslateMode.current,
  }) async {
    final request = (chapter: chapter, language: language, book: book, force: force, rescan: rescan, mode: mode);
    if (_network?.state.offline == true) {
      _pauseForNetwork(request);
      return;
    }
    final provider = api?.call();
    final fast = provider is MiraiTranslator;
    _invalidate();
    _active = request;
    _resumeNetwork = null;
    final gen = _gen;
    bool stale() => gen != _gen || isClosed;
    final images = chapter.images;
    final previous = state.chapterUrl == chapter.url && _language == language
        ? state.pages
        : const <String, ComicPageText>{};
    _language = language;
    emit(
      ComicTranslateState(
        enabled: true,
        showOriginal: state.showOriginal,
        chapterUrl: chapter.url,
        pages: {
          for (final url in images)
            if (previous.containsKey(url)) url: previous[url]!,
        },
        total: images.length,
        retranslated: force && !rescan ? 0 : null,
        running: true,
      ),
    );
    final headers = {'Referer': chapter.url};
    final bookKey = book ?? chapter.bookUrl ?? chapter.bookTitle;
    final glossary = <String, String>{};
    Future<void> checkpoint() async {
      if (!stale() && state.pages.isNotEmpty) await ComicArchive(chapter, language, state.pages).save();
    }

    final queue = <ComicBubble>[];
    final queuedUrls = <String>{};
    final refreshed = <String>{};
    final crops = <String, String>{};
    final pageOf = <String, String>{}; // id khung → URL ảnh
    var scanning = true;
    var wake = Completer<void>();
    void notify() {
      final previous = wake;
      wake = Completer<void>();
      previous.complete();
    }

    _wake = notify;
    void put(ComicPageText page) {
      if (stale()) return;
      emit(state.copyWith(pages: {...state.pages, page.url: page}));
    }

    // Đổ bản dịch vào đúng khung.
    void apply(Map<String, String> translations, {bool save = false}) {
      if (stale()) return;
      final touched = <String, ComicPageText>{};
      for (final e in translations.entries) {
        final url = pageOf[e.key];
        final page = touched[url] ?? state.pages[url];
        if (url == null || page == null) continue;
        touched[url] = page.withBubbles([
          for (final b in page.bubbles) b.id == e.key ? b.copyWith(translation: e.value) : b,
        ]);
      }
      if (touched.isEmpty) return;
      if (force && !rescan) refreshed.addAll(translations.keys);
      emit(
        state.copyWith(pages: {...state.pages, ...touched}, retranslated: force && !rescan ? refreshed.length : null),
      );
      if (save) {
        for (final p in touched.values) {
          unawaited(_translator.savePage(p, language));
        }
      }
    }

    // Workers take a disjoint prefix synchronously, before any network await.
    Object? failure;
    StackTrace? failureStack;
    var first = true;
    final waiting = Stopwatch();
    final automatic = mode == ComicTranslateMode.current;
    Future<void> worker() async {
      while (!stale() && failure == null) {
        if (queue.isEmpty) {
          if (!scanning) return;
          await wake.future;
          continue;
        }
        final single = mode == ComicTranslateMode.perBubble;
        final limit = mode == ComicTranslateMode.fixed500
            ? 500
            : fast
            ? (first ? 180 : 1000)
            : (first ? 500 : 3500);
        final maxBubbles = fast ? (first && automatic ? 12 : 44) : queue.length + 1;
        final maxImages = fast ? 8 : 16;
        var count = 0, chars = 0, imageCount = 0;
        for (final b in queue) {
          final img = crops.containsKey(b.id) ? 1 : 0;
          if (count > 0 && (chars + b.source.length > limit || imageCount + img > maxImages)) break;
          count++;
          chars += b.source.length;
          imageCount += img;
          if (single || count >= maxBubbles || chars >= limit || imageCount >= maxImages) break;
        }
        final full = single || count < queue.length || count >= maxBubbles || chars >= limit || imageCount >= maxImages;
        if (scanning && !full) {
          if (!fast) {
            await wake.future;
            continue;
          }
          final delay = Duration(milliseconds: first ? 200 : 850) - waiting.elapsed;
          if (delay > Duration.zero) {
            await wake.future.timeout(delay, onTimeout: () {});
            continue;
          }
        }
        final batch = queue.sublist(0, count);
        queue.removeRange(0, count);
        first = false;
        waiting.reset();
        final ids = batch.map((b) => b.id).toSet();
        final reply = await mirai.track(
          () => _translator.translateBatch(
            batch,
            sourceLanguage: language,
            api: provider,
            crops: crops,
            glossary: glossary,
            onPartial: (partial) => apply({
              for (final e in partial.entries)
                if (ids.contains(e.key)) e.key: e.value,
            }),
            isCancelled: stale,
          ),
        );
        if (stale()) return;
        apply({
          for (final b in batch)
            if (reply.translations.containsKey(b.id)) b.id: reply.translations[b.id]!,
        }, save: true);
        for (final b in batch) {
          crops.remove(b.id);
        }
        if (!fast || !single || queue.isEmpty) await checkpoint();
        if (batch.any((b) => !reply.translations.containsKey(b.id))) {
          throw FormatException(tr.comicMissingText);
        }
        final fresh = {
          for (final e in reply.terms.entries)
            if (!glossary.containsKey(e.key)) e.key: e.value,
        };
        if (fresh.isNotEmpty) {
          glossary.addAll(fresh);
          unawaited(_translator.saveGlossary(bookKey, glossary));
        }
      }
    }

    Future<void> runWorker() async {
      try {
        await worker();
      } catch (e, stack) {
        failureStack ??= stack;
        failure ??= e;
        notify();
      }
    }

    final translating = Future.wait([
      for (var i = 0; i < (fast ? MiraiTranslator.comicConcurrency : 1); i++) runWorker(),
    ]);
    final downloads = <int, Future<void>>{};
    void prefetch(int start) {
      for (var i = start; i < images.length && i < start + 3; i++) {
        if (downloads.containsKey(i) || (force && !rescan && state.pages.containsKey(images[i]))) continue;
        final pending = _translator.keepImage(chapter.url, images[i]);
        // The ordered await below propagates errors; the scan may be cancelled before then.
        pending.ignore();
        downloads[i] = pending;
      }
    }

    try {
      final archive = await ComicArchive.find(chapter.url);
      if (stale()) return;
      if (archive != null && archive.language == language) {
        emit(
          state.copyWith(
            pages: {
              for (final url in images)
                if (archive.pages.containsKey(url)) url: archive.pages[url]!,
              ...state.pages,
            },
          ),
        );
      }
      glossary.addAll(await _translator.glossary(bookKey));
      for (var i = 0; i < images.length; i++) {
        if (stale()) return;
        if (failure != null) break;
        final url = images[i];
        if (!queuedUrls.add(url)) {
          downloads.remove(i)?.ignore();
          emit(state.copyWith(scanned: i + 1));
          continue;
        }
        prefetch(i);
        await downloads.remove(i);
        if (stale()) return;
        var page = rescan ? null : state.pages[url] ?? await _translator.cachedPage(url, language);
        if (stale()) return;
        if (page == null) {
          final r = await _translator.recognize(
            url,
            language: language,
            page: i + 1,
            headers: headers,
            isCancelled: stale,
          );
          page = r.page;
          crops.addAll(r.crops);
          if (stale()) return;
          await _translator.savePage(page, language);
        }
        if (stale()) return;
        put(page);
        if (queue.isEmpty) {
          waiting
            ..reset()
            ..start();
        }
        for (final b in page.bubbles) {
          pageOf[b.id] = url;
          if (force || rescan || b.translation == null) queue.add(b);
        }
        emit(state.copyWith(scanned: i + 1));
        notify();
        if (i == 0 && archive == null) await checkpoint();
      }
      scanning = false;
      notify();
      await translating;
      await checkpoint();
      if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
      if (!stale()) emit(state.copyWith(running: false, clearError: true));
    } catch (e) {
      scanning = false;
      notify();
      debugPrint('ComicTranslate: $e');
      if (!stale()) {
        if (isNetworkException(e) || _network?.state.offline == true) {
          _pauseForNetwork(request);
        } else {
          _gen++;
          emit(state.copyWith(running: false, error: e));
        }
      }
    } finally {
      if (identical(_wake, notify)) _wake = null;
      scanning = false;
      notify();
      if (gen == _gen) _active = null;
    }
  }

  void _pauseForNetwork(
    ({ChapterContent chapter, String language, String? book, bool force, bool rescan, ComicTranslateMode mode}) request,
  ) {
    if (isClosed) return;
    _invalidate();
    _active = null;
    _resumeNetwork = request;
    emit(state.copyWith(running: false, error: NetworkUnavailableException()));
  }

  void _onNetwork(NetworkState network) {
    if (network.offline) {
      final active = _active;
      if (state.running && active != null) _pauseForNetwork(active);
      return;
    }
    final request = _resumeNetwork;
    if (request == null || network.connection != NetworkConnection.online) return;
    _resumeNetwork = null;
    unawaited(
      translate(
        request.chapter,
        request.language,
        book: request.book,
        force: request.force,
        rescan: request.rescan,
        mode: request.mode,
      ),
    );
  }
}
