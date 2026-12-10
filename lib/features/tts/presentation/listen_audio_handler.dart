import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import 'tts_player.dart';
import '../../../l10n/l10n.dart';

/// Cầu nối [TtsPlayer] ↔ hệ thống: dịch vụ chạy nền (foreground service),
/// thông báo có nút điều khiển, màn hình khoá, nút tai nghe / bluetooth.
class TtsAudioHandler extends BaseAudioHandler {
  TtsAudioHandler(this._player) {
    _sub = _player.stream.listen(_sync);
    _sync(_player.state);
  }

  final TtsPlayer _player;
  late final StreamSubscription<TtsState> _sub;
  String? _itemKey;

  /// Khởi động dịch vụ nền. Lỗi (thiết bị lạ, thiếu cấu hình) thì vẫn nghe
  /// được khi app mở, chỉ không có thông báo điều khiển.
  static Future<void> init(TtsPlayer player) async {
    try {
      await AudioService.init(
        builder: () => TtsAudioHandler(player),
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

  void _sync(TtsState s) {
    final ch = s.chapter;
    if (!s.active || ch == null) {
      playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.idle, playing: false));
      _itemKey = null;
      return;
    }
    final key = '${ch.url}|${s.bookTitle}';
    if (key != _itemKey) {
      _itemKey = key;
      mediaItem.add(
        MediaItem(
          id: ch.url,
          title: ch.title,
          album: s.bookTitle.isNotEmpty ? s.bookTitle : ch.bookTitle,
          artist: s.translated ? tr.translatedVersion : tr.deviceVoice,
        ),
      );
    }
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

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() => _player.nextParagraph();

  @override
  Future<void> skipToPrevious() => _player.previousParagraph();

  @override
  Future<void> click([MediaButton button = MediaButton.media]) => switch (button) {
    MediaButton.next => _player.nextParagraph(),
    MediaButton.previous => _player.previousParagraph(),
    MediaButton.media => _player.toggle(),
  };

  /// Vuốt app khỏi danh sách đa nhiệm khi đang tạm dừng: tắt hẳn.
  @override
  Future<void> onTaskRemoved() async {
    if (!_player.state.playing) await stop();
  }

  Future<void> dispose() => _sub.cancel();
}
