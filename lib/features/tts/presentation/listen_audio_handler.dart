import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;

import '../../../l10n/l10n.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import 'tts_player.dart';

/// Cầu nối giữa hai trình nghe của app và hệ thống: dịch vụ chạy nền
/// (foreground service), thông báo có nút điều khiển, màn hình khoá, nút tai
/// nghe / bluetooth.
///
/// - [TtsPlayer]: giọng đọc máy đọc chữ của chương.
/// - [AudioBookPlayer]: phát file âm thanh của truyện audio.
///
/// Mỗi lúc chỉ một trình phát chạy (xem [bindExclusive]); thông báo theo trình
/// vừa được bật gần nhất.
class ListenAudioHandler extends BaseAudioHandler with SeekHandler {
  ListenAudioHandler(this._tts, this._audio) {
    _subs.add(_tts.stream.listen(_onTts));
    _subs.add(_audio.stream.listen(_onAudio));
    _audioCurrent = _audio.state.active;
    _sync();
  }

  final TtsPlayer _tts;
  final AudioBookPlayer _audio;
  final _subs = <StreamSubscription<Object?>>[];
  String? _itemKey;

  /// Trình phát đang hiện trên thông báo là [AudioBookPlayer].
  bool _audioCurrent = false;
  bool _watchingAudio = false;

  /// Khởi động dịch vụ nền. Lỗi (thiết bị lạ, thiếu cấu hình) thì vẫn nghe
  /// được khi app mở, chỉ không có thông báo điều khiển.
  static Future<void> init(TtsPlayer tts, AudioBookPlayer audio) async {
    try {
      await AudioService.init(
        builder: () => ListenAudioHandler(tts, audio),
        config: AudioServiceConfig(
          androidNotificationChannelId: 'truyen.tts',
          androidNotificationChannelName: tr.listen,
          androidNotificationChannelDescription: tr.ttsChannelDescription,
          androidNotificationIcon: 'drawable/ic_stat_tts',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: true,
        ),
      );
    } catch (e) {
      debugPrint('AudioService.init: $e');
    }
  }

  /// Bật trình này thì dừng trình kia (không phát chồng hai âm thanh).
  /// Gọi một lần lúc khởi động; vẫn chạy dù [init] lỗi.
  static void bindExclusive(TtsPlayer tts, AudioBookPlayer audio) {
    Future<void>? service;
    void ensureService() {
      service ??= init(tts, audio);
    }

    tts.stream.listen((s) {
      if (s.active) ensureService();
      if ((s.status == TtsStatus.playing || s.status == TtsStatus.loading) && audio.state.active) {
        unawaited(audio.stop());
      }
    });
    audio.stream.listen((s) {
      if (s.active) ensureService();
      if ((s.status == AudioStatus.playing || s.status == AudioStatus.loading) && tts.state.active) {
        unawaited(tts.stop());
      }
    });
  }

  bool get _isAudio => _audio.state.active && (_audioCurrent || !_tts.state.active);

  void _onTts(TtsState s) {
    if (s.status == TtsStatus.playing || s.status == TtsStatus.loading) _audioCurrent = false;
    _sync();
  }

  void _onAudio(AudioBookState s) {
    if (s.status == AudioStatus.playing || s.status == AudioStatus.loading) _audioCurrent = true;
    _sync();
  }

  void _sync() {
    if (_isAudio) return _syncAudio(_audio.state);
    if (_tts.state.active) return _syncTts(_tts.state);
    playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.idle, playing: false));
    _itemKey = null;
  }

  void _setItem(String key, MediaItem Function() build) {
    if (key == _itemKey) return;
    _itemKey = key;
    mediaItem.add(build());
  }

  void _syncTts(TtsState s) {
    final ch = s.chapter!;
    _setItem(
      'tts|${ch.url}|${s.bookTitle}',
      () => MediaItem(
        id: ch.url,
        title: ch.title,
        album: s.bookTitle.isNotEmpty ? s.bookTitle : ch.bookTitle,
        artist: s.translated ? tr.translatedVersion : tr.deviceVoice,
      ),
    );
    final playing = s.status == TtsStatus.playing || s.status == TtsStatus.loading;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.skipToNext, MediaAction.skipToPrevious, MediaAction.playPause},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (s.status) {
          TtsStatus.loading => AudioProcessingState.loading,
          TtsStatus.error => AudioProcessingState.error,
          _ => AudioProcessingState.ready,
        },
        playing: playing,
        errorMessage: s.status == TtsStatus.error ? s.message : null,
        queueIndex: 0,
      ),
    );
  }

  void _syncAudio(AudioBookState s) {
    final t = s.current!;
    final p = _audio.player;
    if (!_watchingAudio) {
      _watchingAudio = true;
      _subs.add(p.playbackEventStream.listen((_) => _sync(), onError: (Object _) {}));
    }
    final cover = s.coverUrl == null ? null : Uri.tryParse(s.coverUrl!);
    _setItem(
      'audio|${t.chapterUrl}|${t.title}|${s.duration?.inSeconds}',
      () => MediaItem(
        id: t.chapterUrl,
        title: t.title,
        album: s.bookTitle,
        artist: tr.audioBook,
        artUri: cover != null && cover.hasScheme ? cover : null,
        duration: s.duration,
      ),
    );
    final playing = p.playing && s.status != AudioStatus.error;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          MediaControl.rewind,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.playPause,
        },
        androidCompactActionIndices: const [0, 2, 4],
        processingState: s.status == AudioStatus.error
            ? AudioProcessingState.error
            : s.status == AudioStatus.loading
            ? AudioProcessingState.loading
            : switch (p.processingState) {
                ProcessingState.idle || ProcessingState.loading => AudioProcessingState.loading,
                ProcessingState.buffering => AudioProcessingState.buffering,
                ProcessingState.ready => AudioProcessingState.ready,
                ProcessingState.completed => AudioProcessingState.completed,
              },
        playing: playing,
        updatePosition: p.position,
        bufferedPosition: p.bufferedPosition,
        speed: p.speed,
        errorMessage: s.status == AudioStatus.error ? s.message : null,
        queueIndex: s.index,
      ),
    );
  }

  @override
  Future<void> play() => _isAudio ? _audio.play() : _tts.play();

  @override
  Future<void> pause() => _isAudio ? _audio.pause() : _tts.pause();

  @override
  Future<void> stop() async {
    await (_isAudio ? _audio.stop() : _tts.stop());
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _isAudio ? _audio.seek(position) : Future.value();

  @override
  Future<void> fastForward() => _isAudio ? _audio.seekBy(const Duration(seconds: 30)) : _tts.nextParagraph();

  @override
  Future<void> rewind() => _isAudio ? _audio.seekBy(const Duration(seconds: -15)) : _tts.previousParagraph();

  @override
  Future<void> skipToNext() => _isAudio ? _audio.next() : _tts.nextParagraph();

  @override
  Future<void> skipToPrevious() => _isAudio ? _audio.previous() : _tts.previousParagraph();

  @override
  Future<void> skipToQueueItem(int index) => _isAudio ? _audio.jumpTo(index) : Future.value();

  @override
  Future<void> click([MediaButton button = MediaButton.media]) => switch (button) {
    MediaButton.next => skipToNext(),
    MediaButton.previous => skipToPrevious(),
    MediaButton.media => _isAudio ? _audio.toggle() : _tts.toggle(),
  };

  /// Vuốt app khỏi danh sách đa nhiệm khi đang tạm dừng: tắt hẳn.
  @override
  Future<void> onTaskRemoved() async {
    final playing = _isAudio ? _audio.player.playing : _tts.state.playing;
    if (!playing) await stop();
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
  }
}
