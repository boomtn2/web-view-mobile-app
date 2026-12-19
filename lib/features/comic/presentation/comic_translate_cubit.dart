import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../../translate/data/api_translator.dart';
import '../../translate/data/translator.dart';
import '../data/comic_archive.dart';
import '../data/comic_translator.dart';
import '../domain/comic_layout.dart';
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
    total: total ?? this.total,
    running: running ?? this.running,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Dịch chương truyện tranh: OCR từng trang theo thứ tự đọc, song song đó gửi
/// các lượt dịch (lượt đầu nhỏ để trang đầu có bản dịch nhanh). Bản dịch hiện
/// dần lên từng khung khi Codex viết tới.
class ComicTranslateCubit extends Cubit<ComicTranslateState> {
  ComicTranslateCubit(this._translator, {this.api, bool enabled = false})
    : super(ComicTranslateState(enabled: enabled));

  ComicTranslateCubit.offline(ComicArchive archive)
    : api = null,
      _translator = ComicTranslator.instance,
      super(ComicTranslateState(enabled: true, chapterUrl: archive.chapter.url, pages: archive.pages));

  final ComicTranslator _translator;
  final ApiTranslator Function()? api;

  /// Tăng mỗi lần bắt đầu / huỷ: lượt cũ thấy khác số thì tự dừng.
  int _gen = 0;

  void setEnabled(bool on) {
    if (!on) _gen++;
    emit(state.copyWith(enabled: on, running: on && state.running));
  }

  void setShowOriginal(bool v) => emit(state.copyWith(showOriginal: v));

  void cancel() {
    _gen++;
    emit(state.copyWith(running: false, error: TranslateException(tr.translationCancelled)));
  }

  /// Bỏ kết quả của chương cũ (mở chương khác).
  void reset() {
    _gen++;
    emit(ComicTranslateState(enabled: state.enabled, showOriginal: state.showOriginal));
  }

  /// Dịch [chapter] ([language]: ngôn ngữ gốc của nguồn). [book]: khoá bảng tên riêng.
  /// [force]: đọc và dịch lại từ đầu, bỏ kết quả đã lưu.
  Future<void> translate(
    ChapterContent chapter,
    String language, {
    String? book,
    bool force = false,
    ComicTranslateMode mode = ComicTranslateMode.current,
  }) async {
    final provider = api?.call();
    final gen = ++_gen;
    bool stale() => gen != _gen || isClosed;
    final images = chapter.images;
    emit(
      ComicTranslateState(
        enabled: true,
        showOriginal: state.showOriginal,
        chapterUrl: chapter.url,
        pages: state.chapterUrl == chapter.url && !force ? state.pages : const {},
        total: images.length,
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
    final crops = <String, String>{};
    final pageOf = <String, String>{}; // id khung → URL ảnh
    var scanning = true;
    var wake = Completer<void>();
    void notify() {
      if (!wake.isCompleted) wake.complete();
    }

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
      emit(state.copyWith(pages: {...state.pages, ...touched}));
      if (save) {
        for (final p in touched.values) {
          unawaited(_translator.savePage(p, language));
        }
      }
    }

    // Luồng dịch: chờ đủ chữ cho một lượt (hoặc OCR xong) rồi gửi.
    Future<void> translateLoop() async {
      var first = true;
      while (!stale()) {
        final chars = queue.fold(0, (n, b) => n + b.source.length);
        final threshold = switch (mode) {
          ComicTranslateMode.perBubble => 1,
          ComicTranslateMode.fixed500 => 500,
          ComicTranslateMode.current => first ? 500 : 3500,
        };
        final enough = mode == ComicTranslateMode.perBubble ? queue.isNotEmpty : chars >= threshold;
        if (queue.isEmpty && !scanning) return;
        if (!enough && scanning) {
          await wake.future;
          wake = Completer<void>();
          continue;
        }
        final batch = switch (mode) {
          ComicTranslateMode.perBubble => [queue.first],
          ComicTranslateMode.fixed500 => comicBatches(
              queue,
              withImage: crops.keys.toSet(),
              firstChars: 500,
              maxChars: 500,
            ).first,
          ComicTranslateMode.current => comicBatches(
              queue,
              withImage: crops.keys.toSet(),
              firstChars: first ? 500 : 3500,
              maxChars: 3500,
            ).first,
        };
        queue.removeRange(0, batch.length);
        first = false;
        final reply = await _translator.translateBatch(
          batch,
          sourceLanguage: language,
          api: provider,
          crops: crops,
          glossary: glossary,
          onPartial: apply,
          isCancelled: stale,
        );
        apply({
          for (final b in batch)
            if (reply.translations.containsKey(b.id)) b.id: reply.translations[b.id]!,
        }, save: true);
        for (final b in batch) {
          crops.remove(b.id);
        }
        await checkpoint();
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

    Object? failure;
    StackTrace? failureStack;
    final translating = translateLoop().catchError((Object e, StackTrace stack) {
      failureStack = stack;
      failure = e;
    });
    try {
      final archive = force ? null : await ComicArchive.find(chapter.url);
      if (stale()) return;
      if (archive != null && archive.language == language) {
        emit(
          state.copyWith(
            pages: {
              for (final url in images)
                if (archive.pages.containsKey(url)) url: archive.pages[url]!,
            },
          ),
        );
      }
      glossary.addAll(await _translator.glossary(bookKey));
      for (var i = 0; i < images.length; i++) {
        if (stale()) return;
        if (failure != null) break;
        final url = images[i];
        await _translator.keepImage(chapter.url, url);
        if (stale()) return;
        var page =
            (archive?.language == language ? archive?.pages[url] : null) ??
            (force ? null : await _translator.cachedPage(url, language));
        if (page == null) {
          final r = await _translator.recognize(url, language: language, page: i + 1, headers: headers);
          page = r.page;
          crops.addAll(r.crops);
          unawaited(_translator.savePage(page, language));
        }
        if (stale()) return;
        put(page);
        if (i == 0 && archive == null) await checkpoint();
        for (final b in page.bubbles) {
          pageOf[b.id] = url;
          if (b.translation == null) queue.add(b);
        }
        emit(state.copyWith(scanned: i + 1));
        notify();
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
        _gen++;
        emit(state.copyWith(running: false, error: e));
      }
    } finally {
      scanning = false;
      notify();
    }
  }
}
