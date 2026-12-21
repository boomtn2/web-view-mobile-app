import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/error/exceptions.dart';
import '../../../l10n/l10n.dart';
import '../../library/domain/chapter_repository.dart';
import '../../source/domain/book.dart';
import '../../tts/data/listen_store.dart';

enum AudioStatus { idle, loading, playing, paused, error }

/// Một bài trong danh sách phát: một chương của truyện audio.
class AudioTrack {
  const AudioTrack({required this.title, required this.chapterUrl, this.audioUrl});

  factory AudioTrack.fromRef(ChapterRef c) => AudioTrack(title: c.title, chapterUrl: c.url, audioUrl: c.audioUrl);

  final String title;
  final String chapterUrl;

  /// Link file âm thanh; null thì mở trang chương để lấy (lúc sắp phát).
  final String? audioUrl;

  AudioTrack copyWith({String? title, String? audioUrl}) =>
      AudioTrack(title: title ?? this.title, chapterUrl: chapterUrl, audioUrl: audioUrl ?? this.audioUrl);
}

class AudioBookState {
  const AudioBookState({
    this.status = AudioStatus.idle,
    this.bookUrl,
    this.bookTitle = '',
    this.coverUrl,
    this.tracks = const [],
    this.index = 0,
    this.duration,
    this.speed = 1.0,
    this.message,
  });

  final AudioStatus status;
  final String? bookUrl;
  final String bookTitle;
  final String? coverUrl;
  final List<AudioTrack> tracks;

  /// Bài đang phát trong [tracks].
  final int index;

  /// Độ dài bài đang phát (null khi chưa biết).
  final Duration? duration;
  final double speed;

  /// Thông báo / lỗi cho người dùng.
  final String? message;

  bool get active => status != AudioStatus.idle && tracks.isNotEmpty;
  bool get playing => status == AudioStatus.playing;
  AudioTrack? get current => tracks.isEmpty ? null : tracks[index.clamp(0, tracks.length - 1)];
  String? get chapterUrl => current?.chapterUrl;
  bool get hasNext => index < tracks.length - 1;
  bool get hasPrevious => index > 0;

  AudioBookState copyWith({
    AudioStatus? status,
    List<AudioTrack>? tracks,
    int? index,
    Duration? duration,
    bool clearDuration = false,
    double? speed,
    String? message,
    bool clearMessage = false,
  }) => AudioBookState(
    status: status ?? this.status,
    bookUrl: bookUrl,
    bookTitle: bookTitle,
    coverUrl: coverUrl,
    tracks: tracks ?? this.tracks,
    index: index ?? this.index,
    duration: clearDuration ? null : (duration ?? this.duration),
    speed: speed ?? this.speed,
    message: clearMessage ? null : (message ?? this.message),
  );
}

/// Nghe truyện audio: phát lần lượt file âm thanh (mp3…) của các chương như
/// một danh sách phát.
///
/// - Link âm thanh lấy từ mục lục ([ChapterRef.audioUrl]) hoặc, nếu mục lục
///   không có, từ trang chương ([ChapterContent.audioUrl]) ngay trước khi phát.
/// - Hết bài tự sang bài sau; hết danh sách mà chương cuối có `nextUrl` thì
///   nối tiếp chương đó (nguồn không có mục lục đầy đủ).
/// - Lưu chỗ nghe dở (bài + giây) vào [ListenStore] để "Nghe tiếp".
class AudioBookPlayer extends Cubit<AudioBookState> {
  AudioBookPlayer({required this._chapters, required this._store, required this._loadBook, AudioPlayer? player})
    : super(AudioBookState(speed: _store.prefs.audioSpeed)) {
    if (player != null) _attach(player);
    _store.ready.addListener(_restorePrefs);
  }

  void _restorePrefs() => emit(state.copyWith(speed: _store.prefs.audioSpeed));

  AudioPlayer _attach(AudioPlayer player) {
    _instance = player;
    _subs.add(player.playerStateStream.listen(_onPlayerState, onError: _onPlayerError));
    _subs.add(
      player.durationStream.listen((d) {
        if (!isClosed && state.active && d != state.duration) {
          emit(state.copyWith(duration: d, clearDuration: d == null));
        }
      }),
    );
    unawaited(player.setSpeed(state.speed).catchError((_) {}));
    _subs.add(
      stream.map((s) => s.playing).distinct().listen((playing) {
        _saveTimer?.cancel();
        if (playing && !isClosed) {
          _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
            if (state.playing) _record();
          });
        }
      }),
    );
    return player;
  }

  final ChapterRepository _chapters;
  final ListenStore _store;
  final Future<BookDetail?> Function(String bookUrl) _loadBook;
  AudioPlayer? _instance;
  AudioPlayer get _player => _instance ?? _attach(AudioPlayer(useProxyForRequestHeaders: false));
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _saveTimer;

  /// Trình phát bên dưới: giao diện / thông báo đọc vị trí, bộ đệm từ đây.
  AudioPlayer get player => _player;

  /// Tăng mỗi lần chuyển bài / dừng: bỏ qua kết quả của lần tải cũ.
  int _gen = 0;

  /// Tăng mỗi khi bắt đầu danh sách mới.
  int _session = 0;

  /// Đang lấy link / mở file của bài hiện tại.
  bool _opening = false;

  /// Phát ngay khi mở xong bài; bấm tạm dừng trong lúc đang mở thì thôi.
  bool _autoplay = true;

  /// Đã xử lý "hết bài" cho lần tải này.
  int _completedGen = -1;

  // --- Bắt đầu -----------------------------------------------------------------

  /// Phát danh sách [tracks] từ bài [start], vị trí [position].
  Future<void> playList({
    required List<AudioTrack> tracks,
    int start = 0,
    Duration position = Duration.zero,
    String? bookUrl,
    String bookTitle = '',
    String? coverUrl,
  }) async {
    if (tracks.isEmpty) return;
    _session++;
    emit(
      AudioBookState(
        status: AudioStatus.loading,
        bookUrl: bookUrl,
        bookTitle: bookTitle,
        coverUrl: coverUrl,
        tracks: List.unmodifiable(tracks),
        index: start.clamp(0, tracks.length - 1),
        speed: state.speed,
      ),
    );
    await _open(state.index, position: position);
  }

  /// Nghe tiếp từ lịch sử: dựng lại danh sách từ mục lục truyện (bản lưu sẵn
  /// hoặc tải mới); không được thì chỉ phát chương đó và nối tiếp theo `nextUrl`.
  Future<void> resume(ListenEntry e) async {
    final session = ++_session;
    _gen++;
    final bookUrl = e.bookUrl.isEmpty ? null : e.bookUrl;
    emit(
      AudioBookState(
        status: AudioStatus.loading,
        bookUrl: bookUrl,
        bookTitle: e.bookTitle,
        tracks: [AudioTrack(title: e.chapterTitle, chapterUrl: e.chapterUrl)],
        speed: state.speed,
        message: tr.openingChapter(e.chapterTitle),
      ),
    );
    var tracks = state.tracks;
    var start = 0;
    String? cover;
    if (bookUrl != null) {
      try {
        final book = await _loadBook(bookUrl);
        final list = [for (final c in book?.index.chapters ?? const <ChapterRef>[]) AudioTrack.fromRef(c)];
        final i = list.indexWhere((t) => t.chapterUrl == e.chapterUrl);
        if (i >= 0) {
          tracks = list;
          start = i;
        }
        cover = book?.coverUrl;
      } catch (err) {
        debugPrint('AudioBookPlayer.resume: $err');
      }
    }
    if (session != _session || isClosed) return;
    await playList(
      tracks: tracks,
      start: start,
      position: Duration(milliseconds: e.positionMs),
      bookUrl: bookUrl,
      bookTitle: e.bookTitle,
      coverUrl: cover,
    );
  }

  // --- Điều khiển ----------------------------------------------------------------

  Future<void> play() async {
    if (!state.active || state.status == AudioStatus.loading) return;
    if (_opening) {
      // Đang mở bài (đã bấm tạm dừng giữa chừng): mở xong thì phát.
      _autoplay = true;
      emit(state.copyWith(status: AudioStatus.loading));
      return;
    }
    final ps = _player.processingState;
    if (state.status == AudioStatus.error || ps == ProcessingState.idle) {
      // Lỗi / chưa mở file: mở lại bài hiện tại ở chỗ đang dừng.
      return _open(state.index, position: _player.position);
    }
    if (ps == ProcessingState.completed) await _player.seek(Duration.zero);
    unawaited(_player.play());
  }

  Future<void> pause() async {
    if (!state.active) return;
    _autoplay = false;
    if (_opening) emit(state.copyWith(status: AudioStatus.paused));
    await _player.pause();
    _record();
    unawaited(_store.flush());
  }

  Future<void> toggle() => state.playing || state.status == AudioStatus.loading ? pause() : play();

  /// Kết thúc phiên nghe (ẩn trình điều khiển, tắt thông báo).
  Future<void> stop() async {
    _gen++;
    _session++;
    if (state.active) _record();
    unawaited(_store.flush());
    try {
      await _player.stop();
    } catch (_) {}
    if (!isClosed) emit(AudioBookState(speed: state.speed));
  }

  Future<void> next() async {
    if (!state.active) return;
    if (state.hasNext) return _open(state.index + 1);
    await _continueAfterList(force: true);
  }

  /// Nghe được hơn 5 giây thì về đầu bài; không thì sang bài trước.
  Future<void> previous() async {
    if (!state.active) return;
    if (_player.position > const Duration(seconds: 5) || !state.hasPrevious) return seek(Duration.zero);
    await _open(state.index - 1);
  }

  Future<void> jumpTo(int index) async {
    if (!state.active || index < 0 || index >= state.tracks.length) return;
    await _open(index);
  }

  Future<void> seek(Duration position) async {
    if (!state.active) return;
    final d = state.duration;
    var p = position < Duration.zero ? Duration.zero : position;
    if (d != null && p > d) p = d;
    await _player.seek(p);
    _record();
  }

  Future<void> seekBy(Duration delta) => seek(_player.position + delta);

  Future<void> setSpeed(double speed) async {
    final v = speed.clamp(0.5, 3.0);
    _store.savePrefs(_store.prefs.copyWith(audioSpeed: v));
    emit(state.copyWith(speed: v));
    await _player.setSpeed(v);
  }

  // --- Mở bài ----------------------------------------------------------------------

  Future<void> _open(int i, {Duration position = Duration.zero}) async {
    final gen = ++_gen;
    final session = _session;
    _opening = true;
    _autoplay = true;
    emit(state.copyWith(status: AudioStatus.loading, index: i, clearDuration: true, clearMessage: true));
    try {
      final track = await _resolve(i, session);
      if (gen != _gen || isClosed) return;
      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(track.audioUrl!), headers: _headers(track)),
        initialPosition: position,
      );
      if (gen != _gen || isClosed) return;
      _opening = false;
      _record();
      if (_autoplay) {
        unawaited(_player.play());
      } else {
        emit(state.copyWith(status: AudioStatus.paused));
      }
      _prefetch(i + 1);
    } on PlayerInterruptedException {
      // Đã chuyển sang bài khác trong lúc đang mở bài này.
    } catch (e) {
      if (gen == _gen && !isClosed) _fail(tr.audioLoadFailed(e is PlayerException ? (e.message ?? e.code) : e));
    } finally {
      if (gen == _gen) _opening = false;
    }
  }

  /// Bài [i] kèm link âm thanh (lấy từ trang chương nếu mục lục không có).
  Future<AudioTrack> _resolve(int i, int session) async {
    final t = state.tracks[i];
    if (t.audioUrl != null) return t;
    final c = await _chapters.get(t.chapterUrl);
    final url = c.audioUrl;
    if (url == null) throw SourceException(tr.errNoAudio);
    final resolved = t.copyWith(audioUrl: url, title: t.title.isEmpty ? c.title : null);
    if (session == _session && !isClosed && i < state.tracks.length) {
      emit(state.copyWith(tracks: List.unmodifiable([...state.tracks]..[i] = resolved)));
    }
    return resolved;
  }

  /// Tải trước trang chương của bài sau (để có link ngay khi chuyển bài).
  void _prefetch(int i) {
    if (i < state.tracks.length && state.tracks[i].audioUrl == null) _chapters.prefetch(state.tracks[i].chapterUrl);
  }

  /// Nhiều trang chặn tải file từ nơi khác: gửi kèm trang chương làm Referer.
  static Map<String, String> _headers(AudioTrack t) {
    final page = Uri.tryParse(t.chapterUrl);
    return page == null || !page.hasScheme ? const {} : {'Referer': t.chapterUrl};
  }

  // --- Sự kiện trình phát ---------------------------------------------------------------

  void _onPlayerState(PlayerState p) {
    if (isClosed || !state.active || _opening || state.status == AudioStatus.error) return;
    if (p.processingState == ProcessingState.completed) {
      if (_completedGen == _gen) return;
      _completedGen = _gen;
      _record(finished: true);
      unawaited(state.hasNext ? _open(state.index + 1) : _continueAfterList());
      return;
    }
    if (p.processingState == ProcessingState.idle) return;
    final buffering = p.processingState == ProcessingState.loading || p.processingState == ProcessingState.buffering;
    final status = p.playing ? (buffering ? AudioStatus.loading : AudioStatus.playing) : AudioStatus.paused;
    if (status != state.status) emit(state.copyWith(status: status, clearMessage: status == AudioStatus.playing));
  }

  void _onPlayerError(Object e, StackTrace _) {
    if (isClosed || !state.active) return;
    _fail(tr.audioLoadFailed(e is PlayerException ? (e.message ?? e.code) : e));
  }

  /// Hết danh sách: chương cuối có `nextUrl` (nguồn không trả đủ mục lục) thì
  /// thêm chương đó vào danh sách và phát tiếp; không thì dừng.
  Future<void> _continueAfterList({bool force = false}) async {
    final session = _session;
    final last = state.current;
    String? nextUrl;
    if (last != null) {
      try {
        nextUrl = (await _chapters.get(last.chapterUrl)).nextUrl;
      } catch (_) {}
    }
    if (session != _session || isClosed) return;
    if (nextUrl != null && !state.tracks.any((t) => t.chapterUrl == nextUrl)) {
      emit(
        state.copyWith(
          tracks: List.unmodifiable([...state.tracks, AudioTrack(title: '', chapterUrl: nextUrl)]),
        ),
      );
      return _open(state.tracks.length - 1);
    }
    if (force) return;
    emit(state.copyWith(status: AudioStatus.paused, message: tr.audioListEnded));
  }

  void _fail(String message) {
    _gen++;
    _opening = false;
    unawaited(_player.pause().catchError((_) {}));
    if (!isClosed) emit(state.copyWith(status: AudioStatus.error, message: message));
  }

  void _record({bool finished = false}) {
    final t = state.current;
    if (t == null) return;
    final duration = state.duration ?? _player.duration;
    final pos = finished && duration != null ? duration : _player.position;
    _store.record(
      ListenEntry(
        bookUrl: state.bookUrl ?? '',
        bookTitle: state.bookTitle,
        chapterUrl: t.chapterUrl,
        chapterTitle: t.title,
        paragraph: state.index,
        totalParagraphs: state.tracks.length,
        translated: false,
        updatedAt: DateTime.now(),
        audio: true,
        positionMs: pos.inMilliseconds,
        durationMs: duration?.inMilliseconds ?? 0,
      ),
    );
  }

  @override
  Future<void> close() async {
    _store.ready.removeListener(_restorePrefs);
    _saveTimer?.cancel();
    if (state.active) _record();
    for (final s in _subs) {
      await s.cancel();
    }
    await _instance?.dispose();
    await _store.flush();
    return super.close();
  }
}
