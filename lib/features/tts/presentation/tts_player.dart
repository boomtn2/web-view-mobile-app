import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/l10n.dart';
import '../../library/domain/chapter_repository.dart';
import '../../source/domain/book.dart';
import '../../translate/data/saved_translation.dart';
import '../../translate/data/translator.dart';
import '../data/listen_store.dart';
import '../data/tts_engine.dart';
import '../domain/tts_text.dart';

enum TtsStatus { idle, loading, playing, paused, error }

class TtsState {
  const TtsState({
    this.status = TtsStatus.idle,
    this.reviewVoice,
    this.bookUrl,
    this.bookTitle = '',
    this.chapter,
    this.paragraphs = const [],
    this.translated = false,
    this.chunks = const [],
    this.index = 0,
    this.message,
    this.prefs = const TtsPrefs(),
  });

  final TtsStatus status;
  final String? reviewVoice;
  final String? bookUrl;
  final String bookTitle;
  final ChapterContent? chapter;

  /// Văn bản đang đọc (bản gốc hoặc bản dịch).
  final List<String> paragraphs;
  final bool translated;
  final List<TtsChunk> chunks;

  /// Mẩu đang đọc trong [chunks].
  final int index;

  /// Thông báo / lỗi cho người dùng.
  final String? message;
  final TtsPrefs prefs;

  /// Có phiên nghe (đang đọc, tạm dừng, đang mở chương…).
  bool get active => status != TtsStatus.idle && chapter != null;
  bool get playing => status == TtsStatus.playing;
  String? get chapterUrl => chapter?.url;

  /// Đoạn đang đọc (-1 = tiêu đề).
  int get paragraph => chunks.isEmpty ? -1 : chunks[index.clamp(0, chunks.length - 1)].paragraph;

  double get fraction => chunks.isEmpty ? 0 : index / chunks.length;

  TtsState copyWith({
    TtsStatus? status,
    String? bookUrl,
    String? bookTitle,
    ChapterContent? chapter,
    List<String>? paragraphs,
    bool? translated,
    List<TtsChunk>? chunks,
    int? index,
    String? message,
    bool clearMessage = false,
    TtsPrefs? prefs,
  }) => TtsState(
    status: status ?? this.status,
    reviewVoice: reviewVoice,
    bookUrl: bookUrl ?? this.bookUrl,
    bookTitle: bookTitle ?? this.bookTitle,
    chapter: chapter ?? this.chapter,
    paragraphs: paragraphs ?? this.paragraphs,
    translated: translated ?? this.translated,
    chunks: chunks ?? this.chunks,
    index: index ?? this.index,
    message: clearMessage ? null : (message ?? this.message),
    prefs: prefs ?? this.prefs,
  );
}

/// Máy dịch để lấy bản dịch chương sau khi nghe liên tục.
/// [background] = dịch được khi app ở nền (Codex Host); ChatGPT web thì chỉ dùng bản đã dịch sẵn.
typedef TtsTranslatorProvider = ({ChapterTranslator translator, bool background}) Function();

class _Prepared {
  const _Prepared(this.chapter, this.paragraphs, this.translated, this.note);
  final ChapterContent chapter;
  final List<String> paragraphs;
  final bool translated;
  final String? note;
}

/// Nghe truyện bằng giọng đọc trên máy.
///
/// - Chia chương thành mẩu ngắn ([chunkChapter]) và luôn xếp sẵn [_depth] mẩu
///   trong hàng đợi máy đọc: không ngắt quãng, đọc được khi tắt màn hình.
/// - Hết chương tự mở chương sau (tải trước từ khi nghe được 60%).
/// - Lưu chỗ nghe dở theo truyện ([ListenStore]) để "Nghe tiếp".
/// - Máy đọc treo (không báo xong) thì tự khởi động lại mẩu đang đọc.
class TtsPlayer extends Cubit<TtsState> {
  TtsPlayer({
    required this._chapters,
    required this._store,
    required this._translators,
    required this._sourceLanguageOf,
    TtsEngine? engine,
  }) : super(TtsState(prefs: _store.prefs)) {
    if (engine != null) _instance = _bind(engine);
    _store.ready.addListener(_restorePrefs);
  }

  void _restorePrefs() => emit(state.copyWith(prefs: _store.prefs));

  TtsEngine _bind(TtsEngine engine) => engine
    ..onDone = _onDone
    ..onError = _onError;

  /// Số mẩu xếp sẵn trong hàng đợi máy đọc.
  static const _depth = 2;

  final ChapterRepository _chapters;
  final ListenStore _store;
  final TtsTranslatorProvider _translators;
  final String Function(String) _sourceLanguageOf;
  TtsEngine? _instance;
  TtsEngine get _engine => _instance ??= _bind(TtsEngine());

  ListenStore get store => _store;
  TtsEngine get engine => _engine;

  /// Tăng mỗi lần dừng / đọc lại: bỏ qua kết quả của lần đọc cũ.
  int _gen = 0;

  /// Mẩu cuối đã đưa vào hàng đợi.
  int _queued = -1;

  /// Ngay sau khi dừng máy đọc có thể còn vài báo "xong" đến muộn.
  DateTime _ignoreDoneUntil = DateTime.fromMillisecondsSinceEpoch(0);
  int _errors = 0;
  int _stalls = 0;
  Timer? _watchdog;

  String _sourceLanguage = 'vi';
  Future<_Prepared>? _next;
  String? _nextUrl;
  int _preparation = 0;
  bool _skipPrefetch = false;
  bool _preparingTranslation = false;

  void _clearPreparation() {
    _preparation++;
    _preparingTranslation = false;
    _next = null;
    _nextUrl = null;
  }

  /// Stop speculative translation only. The current audio session can keep playing.
  bool cancelPrefetch(String? chapterUrl) {
    if (chapterUrl == null || state.chapterUrl != chapterUrl || !state.translated) return false;
    _skipPrefetch = true;
    if (_next == null || !_preparingTranslation) return false;
    _clearPreparation();
    return true;
  }

  /// Đang dừng đọc để áp giọng / tốc độ mới, xong sẽ đọc tiếp.
  bool _reapplying = false;

  AudioSession? _session;
  bool _resumeAfterInterruption = false;
  final _subs = <StreamSubscription<Object?>>[];

  // --- Bắt đầu / nghe tiếp ---------------------------------------------------

  /// Temporary playback. Keep the chapter's listening position and voice preferences intact.
  Future<void> startReview(ChapterContent chapter, List<String> lines, String voice, {int fromParagraph = 0}) async {
    final chunks = chunkChapter('', lines);
    if (chunks.isEmpty) return;
    _clearPreparation();
    final gen = ++_gen;
    _watchdog?.cancel();
    if (state.active) _record();
    emit(
      TtsState(
        prefs: state.prefs,
        status: TtsStatus.loading,
        reviewVoice: voice,
        chapter: ChapterContent(
          url: chapter.url,
          title: chapter.title,
          bookTitle: chapter.bookTitle,
          paragraphs: lines,
        ),
        bookTitle: chapter.bookTitle,
        paragraphs: lines,
        chunks: chunks,
        index: chunks.indexWhere((c) => c.paragraph >= fromParagraph).clamp(0, chunks.length - 1),
      ),
    );
    await _engine.stop();
    if (gen != _gen || isClosed) return;
    await _ensureSession();
    if (gen != _gen || isClosed) return;
    await _configure();
    if (gen == _gen && !isClosed && state.status == TtsStatus.loading) await _speakFrom(state.index);
  }

  /// Nghe chương đang mở trong trình đọc, từ đoạn [fromParagraph] (-1 = tiêu đề).
  Future<void> start({
    required ChapterContent chapter,
    required List<String> paragraphs,
    String? bookUrl,
    String bookTitle = '',
    bool translated = false,
    String? sourceLanguage,
    int fromParagraph = -1,
  }) async {
    _clearPreparation();
    _gen++;
    _watchdog?.cancel();
    await _engine.stop();
    if (isClosed) return;
    emit(TtsState(status: TtsStatus.loading, prefs: state.prefs));
    _sourceLanguage = sourceLanguage ?? _sourceLanguageOf(chapter.url);
    await _ensureSession();
    final ok = await _setChapter(
      _Prepared(chapter, paragraphs, translated, null),
      bookUrl: bookUrl ?? chapter.bookUrl,
      bookTitle: bookTitle.isNotEmpty ? bookTitle : chapter.bookTitle,
    );
    if (ok) await _speakFrom(_chunkOfParagraph(fromParagraph));
  }

  /// Nghe tiếp từ lịch sử: tự tải chương (và bản dịch nếu lúc trước nghe bản dịch).
  Future<void> resume(ListenEntry e) async {
    _clearPreparation();
    final gen = ++_gen;
    await _engine.stop();
    emit(
      TtsState(
        prefs: state.prefs,
        status: TtsStatus.loading,
        bookUrl: e.bookUrl.isEmpty ? null : e.bookUrl,
        bookTitle: e.bookTitle,
        message: tr.openingChapter(e.chapterTitle),
      ),
    );
    try {
      _sourceLanguage = _sourceLanguageOf(e.chapterUrl);
      await _ensureSession();
      final prepared = await _prepare(e.chapterUrl, translated: e.translated);
      if (gen != _gen || isClosed) return;
      final ok = await _setChapter(prepared, bookUrl: e.bookUrl.isEmpty ? null : e.bookUrl, bookTitle: e.bookTitle);
      if (ok) await _speakFrom(_chunkOfParagraph(e.paragraph));
    } catch (err) {
      if (gen == _gen && !isClosed) _fail(tr.errOpenChapter(err));
    }
  }

  // --- Điều khiển ------------------------------------------------------------

  Future<void> play() async {
    if (state.chapter == null || state.chunks.isEmpty) return;
    if (state.playing || state.status == TtsStatus.loading) return;
    await _ensureSession();
    // Đã nghe hết chương: bấm phát thì nghe lại từ đầu.
    final i = state.index >= state.chunks.length - 1 && state.message == _endMessage ? 0 : state.index;
    await _speakFrom(i);
  }

  Future<void> pause() async {
    if (!state.active) return;
    _gen++;
    _watchdog?.cancel();
    await _engine.stop();
    if (isClosed) return;
    emit(state.copyWith(status: TtsStatus.paused));
    _record();
    unawaited(_store.flush());
  }

  Future<void> toggle() => state.playing || state.status == TtsStatus.loading ? pause() : play();

  /// Kết thúc phiên nghe (ẩn trình điều khiển, tắt thông báo).
  Future<void> stop() async {
    _gen++;
    _watchdog?.cancel();
    _clearPreparation();
    await _engine.stop();
    if (state.active) _record();
    unawaited(_store.flush());
    unawaited(_session?.setActive(false).catchError((_) => false));
    if (!isClosed) emit(TtsState(prefs: state.prefs));
  }

  /// Đoạn sau (hết chương thì sang chương sau).
  Future<void> nextParagraph() async {
    if (state.chunks.isEmpty) return;
    final p = state.paragraph;
    final i = state.chunks.indexWhere((c) => c.paragraph > p);
    if (i < 0) return _chapterEnded(force: true);
    await _jump(i);
  }

  /// Về đầu đoạn đang đọc; nếu đang ở đầu đoạn thì về đoạn trước.
  Future<void> previousParagraph() async {
    if (state.chunks.isEmpty) return;
    final p = state.paragraph;
    final first = state.chunks.indexWhere((c) => c.paragraph == p);
    var i = first;
    if (state.index <= first && first > 0) {
      final prevP = state.chunks[first - 1].paragraph;
      i = state.chunks.indexWhere((c) => c.paragraph == prevP);
    }
    await _jump(i.clamp(0, state.chunks.length - 1));
  }

  Future<void> seekReview(int paragraph) async {
    if (state.reviewVoice == null || state.chunks.isEmpty) return;
    await _jump(_chunkOfParagraph(paragraph));
  }

  Future<void> _jump(int i) async {
    if (state.playing || state.status == TtsStatus.loading) {
      await _speakFrom(i);
    } else {
      emit(state.copyWith(index: i, clearMessage: true));
      _record();
    }
  }

  Future<void> setSpeed(double speed) => _updatePrefs(state.prefs.copyWith(speed: speed));

  Future<void> setPitch(double pitch) => _updatePrefs(state.prefs.copyWith(pitch: pitch));

  void setAutoNext(bool v) => _updatePrefs(state.prefs.copyWith(autoNext: v), reapply: false);

  Future<void> setVoice(String language, TtsVoice? voice) {
    final voices = Map<String, Map<String, String>>.from(state.prefs.voices);
    if (voice == null) {
      voices.remove(language);
    } else {
      voices[language] = voice.toMap();
    }
    _engine.resetLanguage(); // áp lại cả ngôn ngữ để bỏ giọng cũ
    return _updatePrefs(state.prefs.copyWith(voices: voices));
  }

  /// Ngôn ngữ giọng đọc của chương đang nghe.
  String get speechLanguage => detectSpeechLanguage(state.paragraphs);

  Future<void> _updatePrefs(TtsPrefs p, {bool reapply = true}) async {
    // Tốc độ truyện audio do AudioBookPlayer đổi: lấy bản mới nhất trong store.
    p = p.copyWith(audioSpeed: _store.prefs.audioSpeed);
    _store.savePrefs(p);
    emit(state.copyWith(prefs: p));
    if (!reapply || state.chapter == null) return;
    // Đang đọc: dừng hẳn trước khi đổi giọng. Nạp giọng mới mất vài giây; nếu vẫn để
    // "đang phát" thì giọng cũ đọc xong mẩu nào lại được nạp tiếp mẩu sau, và hai giọng
    // đọc chồng lên nhau.
    final resume = state.playing || (_reapplying && state.status == TtsStatus.loading);
    if (resume) {
      _gen++;
      _watchdog?.cancel();
      _reapplying = true;
      await _engine.stop();
      if (isClosed) return;
      emit(state.copyWith(status: TtsStatus.loading));
    }
    final gen = _gen;
    await _configure();
    // Đọc lại mẩu hiện tại để nghe ngay tốc độ / giọng mới (trừ khi đã có lệnh khác chen vào).
    if (resume && gen == _gen && !isClosed && state.status == TtsStatus.loading) await _speakFrom(state.index);
  }

  // --- Hàng đợi --------------------------------------------------------------

  Future<void> _speakFrom(int i) async {
    final gen = ++_gen;
    _reapplying = false;
    _watchdog?.cancel();
    await _engine.stop();
    _ignoreDoneUntil = DateTime.now().add(const Duration(milliseconds: 150));
    if (gen != _gen || isClosed || state.chunks.isEmpty) return;
    final index = i.clamp(0, state.chunks.length - 1);
    emit(state.copyWith(status: TtsStatus.playing, index: index, clearMessage: true));
    unawaited(_session?.setActive(true).catchError((_) => false));
    _queued = index - 1;
    _record();
    await _fill(gen);
  }

  Future<void> _fill(int gen) async {
    while (gen == _gen && _queued < state.index + _depth - 1 && _queued < state.chunks.length - 1) {
      _queued++;
      final ok = await _engine.enqueue(state.chunks[_queued].text);
      if (gen != _gen || isClosed) return;
      if (!ok) {
        _fail(tr.ttsNoResponse);
        return;
      }
      if (_queued == state.index) _armWatchdog(gen);
    }
  }

  void _onDone() {
    if (isClosed || !state.playing || DateTime.now().isBefore(_ignoreDoneUntil)) return;
    _errors = 0;
    _stalls = 0;
    _advance();
  }

  void _onError(String msg) {
    if (isClosed || !state.playing) return;
    debugPrint('TTS error: $msg');
    if (++_errors >= 3) {
      _fail(tr.ttsRepeatedErrors(msg));
      return;
    }
    _advance(); // bỏ qua mẩu lỗi
  }

  void _advance() {
    final next = state.index + 1;
    if (next >= state.chunks.length) {
      _watchdog?.cancel();
      unawaited(_chapterEnded());
      return;
    }
    final paragraphChanged = state.chunks[next].paragraph != state.paragraph;
    emit(state.copyWith(index: next));
    if (paragraphChanged) _record();
    _armWatchdog(_gen);
    unawaited(_fill(_gen));
    if (next >= state.chunks.length * 0.6) _prefetchNext();
  }

  /// Máy đọc không báo xong quá lâu (bị hệ thống tắt, đổi engine…): đọc lại mẩu hiện tại.
  void _armWatchdog(int gen) {
    _watchdog?.cancel();
    final text = state.chunks[state.index].text;
    final perChar = text.runes.any((r) => r >= 0x4E00 && r <= 0x9FFF) ? 260 : 110;
    final ms = (text.length * perChar / state.prefs.speed).round() * _depth + 10000;
    _watchdog = Timer(Duration(milliseconds: ms), () {
      if (gen != _gen || !state.playing || isClosed) return;
      if (++_stalls >= 3) {
        _fail(tr.ttsStuck);
      } else {
        unawaited(_speakFrom(state.index));
      }
    });
  }

  void _fail(String message) {
    _gen++;
    _watchdog?.cancel();
    unawaited(_engine.stop());
    if (!isClosed) emit(state.copyWith(status: TtsStatus.error, message: message));
    _record();
  }

  // --- Chương ----------------------------------------------------------------

  static String get _endMessage => tr.ttsChapterEnded;

  Future<void> _chapterEnded({bool force = false}) async {
    final ch = state.chapter;
    if (ch == null) return;
    if (state.reviewVoice != null) return stop();
    if (ch.nextUrl == null || (!state.prefs.autoNext && !force)) {
      _gen++;
      await _engine.stop();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: TtsStatus.paused,
          index: state.chunks.length - 1,
          message: ch.nextUrl == null ? tr.ttsBookEnded : _endMessage,
        ),
      );
      _record();
      return;
    }
    final gen = ++_gen;
    await _engine.stop();
    emit(state.copyWith(status: TtsStatus.loading, message: tr.openingNextChapter));
    try {
      final prepared = await _takeNext(ch.nextUrl!);
      if (gen != _gen || isClosed) return;
      final ok = await _setChapter(prepared, bookUrl: state.bookUrl, bookTitle: state.bookTitle);
      if (ok && gen == _gen) await _speakFrom(0);
    } catch (e) {
      if (gen == _gen && !isClosed) _fail(tr.errOpenNextChapter(e));
    }
  }

  void _prefetchNext() {
    if (_skipPrefetch) return;
    final url = state.chapter?.nextUrl;
    if (url == null || !state.prefs.autoNext || _nextUrl == url) return;
    _nextUrl = url;
    _next = _prepare(url, translated: state.translated)..ignore();
  }

  Future<_Prepared> _takeNext(String url) {
    final f = _nextUrl == url && _next != null ? _next! : _prepare(url, translated: state.translated);
    _next = null;
    _nextUrl = null;
    return f;
  }

  /// Tải chương [url]; nếu đang nghe bản dịch thì lấy bản dịch (có sẵn, hoặc
  /// dịch qua Codex Host). Không dịch được thì đọc bản gốc và báo cho người dùng.
  Future<_Prepared> _prepare(String url, {required bool translated}) async {
    final token = _preparation;
    bool stale() => isClosed || token != _preparation;
    _preparingTranslation = translated;
    try {
      return await _prepareChapter(url, translated, stale);
    } finally {
      if (!stale()) _preparingTranslation = false;
    }
  }

  Future<_Prepared> _prepareChapter(String url, bool translated, bool Function() stale) async {
    final chapter = await _chapters.get(url);
    if (stale()) return _Prepared(chapter, chapter.paragraphs, false, null);
    _chapters.prefetch(chapter.nextUrl);
    if (!translated) return _Prepared(chapter, chapter.paragraphs, false, null);
    final saved = await SavedTranslation.lookup(chapter);
    if (stale()) return _Prepared(chapter, chapter.paragraphs, false, null);
    if (saved?.text case final List<String> lines) return _Prepared(chapter, lines, true, null);
    final t = _translators();
    final cached = t.translator.cached(url);
    if (cached != null && cached.isNotEmpty) return _Prepared(chapter, cached, true, null);
    if (!t.background) {
      return _Prepared(chapter, chapter.paragraphs, false, tr.ttsNotTranslated);
    }
    try {
      final out = await t.translator.translateChapter(
        url,
        chapter.paragraphs,
        language: _sourceLanguage,
        isCancelled: stale,
      );
      if (out.isNotEmpty && !stale()) {
        try {
          await SavedTranslation.save(chapter, out);
        } catch (e) {
          debugPrint('Saving speech translation: $e');
        }
        return _Prepared(chapter, out, true, null);
      }
    } catch (e) {
      return _Prepared(chapter, chapter.paragraphs, false, tr.ttsTranslateFailed(e));
    }
    return _Prepared(chapter, chapter.paragraphs, false, null);
  }

  Future<bool> _setChapter(_Prepared p, {String? bookUrl, required String bookTitle}) async {
    _skipPrefetch = false;
    final chunks = chunkChapter(p.chapter.title, p.paragraphs);
    if (chunks.isEmpty) {
      _fail(tr.ttsNoText);
      return false;
    }
    if (_nextUrl != p.chapter.nextUrl) {
      _next = null;
      _nextUrl = null;
    }
    emit(
      state.copyWith(
        status: state.status == TtsStatus.idle ? TtsStatus.loading : state.status,
        chapter: p.chapter,
        paragraphs: p.paragraphs,
        translated: p.translated,
        chunks: chunks,
        index: 0,
        bookUrl: bookUrl,
        bookTitle: bookTitle,
        message: p.note,
        clearMessage: p.note == null,
      ),
    );
    final warning = await _configure();
    if (warning != null && !isClosed) emit(state.copyWith(message: warning));
    return true;
  }

  Future<String?> _configure() async {
    final review = state.reviewVoice;
    final lang = review == null ? detectSpeechLanguage(state.paragraphs) : 'vi';
    try {
      return await _engine.configure(
        language: lang,
        voice: review == null ? state.prefs.voices[lang] : TtsVoice(review, 'vi-VN', sherpa: true).toMap(),
        speed: state.prefs.speed,
        pitch: state.prefs.pitch,
      );
    } on TtsException catch (e) {
      _fail(e.message);
      return null;
    }
  }

  int _chunkOfParagraph(int paragraph) {
    final i = state.chunks.indexWhere((c) => c.paragraph >= paragraph);
    return i < 0 ? 0 : i;
  }

  void _record() {
    if (state.reviewVoice != null) return;
    final ch = state.chapter;
    if (ch == null) return;
    _store.record(
      ListenEntry(
        bookUrl: state.bookUrl ?? '',
        bookTitle: state.bookTitle.isNotEmpty ? state.bookTitle : ch.bookTitle,
        chapterUrl: ch.url,
        chapterTitle: ch.title,
        paragraph: state.paragraph,
        totalParagraphs: state.paragraphs.length,
        translated: state.translated,
        updatedAt: DateTime.now(),
      ),
    );
  }

  // --- Phiên âm thanh: cuộc gọi, tai nghe -------------------------------------

  Future<void> _ensureSession() async {
    if (_session != null) return;
    try {
      final s = await AudioSession.instance;
      await s.configure(const AudioSessionConfiguration.speech());
      _session = s;
      _subs.add(
        s.interruptionEventStream.listen((e) {
          if (e.begin) {
            if (state.playing) {
              _resumeAfterInterruption = e.type != AudioInterruptionType.unknown;
              unawaited(pause());
            }
          } else if (_resumeAfterInterruption && e.type != AudioInterruptionType.unknown) {
            _resumeAfterInterruption = false;
            unawaited(play());
          }
        }),
      );
      // Rút tai nghe: tạm dừng, không phát ra loa.
      _subs.add(s.becomingNoisyEventStream.listen((_) => unawaited(pause())));
    } catch (e) {
      debugPrint('AudioSession: $e');
    }
  }

  @override
  Future<void> close() async {
    _store.ready.removeListener(_restorePrefs);
    _watchdog?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    await _instance?.stop();
    await _instance?.dispose();
    await _store.flush();
    return super.close();
  }
}
