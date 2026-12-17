import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'sherpa_voices.dart';
import 'sherpa_worker.dart';

/// Phần tổng hợp giọng (thay được trong test).
abstract interface class SherpaSynthesizer {
  Future<void> load(SherpaModelFiles files, {required String espeakDir, SherpaProsody prosody});

  /// Đọc [text] ra file WAV [outPath]; trả về số giây (0 = không có gì để đọc).
  Future<double> synth(String text, {required double speed, required String outPath});

  void dispose();
}

class _WorkerSynthesizer implements SherpaSynthesizer {
  _WorkerSynthesizer(this._w);
  final SherpaSynthWorker _w;

  @override
  Future<void> load(
    SherpaModelFiles files, {
    required String espeakDir,
    SherpaProsody prosody = const SherpaProsody(),
  }) => _w.load(files, espeakDir: espeakDir, prosody: prosody);

  @override
  Future<double> synth(String text, {required double speed, required String outPath}) =>
      _w.synth(text, speed: speed, outPath: outPath);

  @override
  void dispose() => _w.dispose();
}

/// Một mẩu văn bản trong hàng đợi: tổng hợp xong thì có [file].
class _Clip {
  _Clip(this.text, this.gen, this.speed) {
    file.future.ignore(); // lỗi được xử lý khi tới lượt phát
  }

  final String text;
  final int gen;
  final double speed;
  final file = Completer<String?>();
}

/// Giọng đọc sherpa-onnx với cùng cách dùng như máy đọc của hệ thống:
/// [enqueue] xếp mẩu vào hàng đợi, mỗi mẩu đọc xong gọi [onDone].
///
/// Mẩu sau được tổng hợp trong lúc mẩu trước đang phát nên gần như không
/// có khoảng lặng. Mỗi lần chỉ gửi một mẩu cho isolate tổng hợp, nên khi
/// dừng / tua thì không phải chờ các mẩu cũ.
class SherpaTts {
  SherpaTts({
    required this.voices,
    Future<SherpaSynthesizer> Function()? synthesizer,
    AudioPlayer Function()? player,
    Future<Directory> Function()? tempDir,
  }) : _newSynth = synthesizer ?? (() async => _WorkerSynthesizer(await SherpaSynthWorker.start())),
       _newPlayer = player ?? (() => AudioPlayer(handleInterruptions: false, useProxyForRequestHeaders: false)),
       _tempDir = tempDir ?? getTemporaryDirectory;

  /// Số file tạm dùng xoay vòng (luôn nhiều hơn số mẩu xếp sẵn).
  static const _slots = 8;

  final SherpaVoiceManager voices;
  final Future<SherpaSynthesizer> Function() _newSynth;
  final AudioPlayer Function() _newPlayer;
  final Future<Directory> Function() _tempDir;

  VoidCallback? onDone;
  void Function(String message)? onError;

  Future<SherpaSynthesizer>? _synth;
  AudioPlayer? _player;
  StreamSubscription<ProcessingState>? _stateSub;
  String? _dir;
  int _slot = 0;

  String? _voiceId;
  double _speed = 1.0;

  /// Tăng mỗi lần [stop]: bỏ qua kết quả của hàng đợi cũ.
  int _gen = 0;
  final _clips = <_Clip>[];
  final _jobs = <_Clip>[];
  bool _synthesizing = false;
  bool _busy = false;
  _Clip? _current;

  /// Giọng đang dùng (id trong [sherpaVietnameseVoices]).
  String? get voiceId => _voiceId;

  Future<SherpaSynthesizer> _synthesizer() => _synth ??= _newSynth().catchError((Object e, StackTrace st) {
    _synth = null;
    Error.throwWithStackTrace(e, st);
  });

  /// Nạp giọng [voiceId] (chỉ nạp lại khi đổi giọng) và đặt tốc độ.
  Future<void> use(String voiceId, {required double speed}) async {
    _speed = speed.clamp(0.3, 3.0);
    if (_voiceId == voiceId) return;
    final files = await voices.prepare(voiceId);
    if (files == null) throw StateError('voice $voiceId not installed');
    final s = await _synthesizer();
    await s.load(
      files,
      espeakDir: await voices.espeakDataDir(),
      prosody: sherpaVoiceById(voiceId)?.prosody ?? const SherpaProsody(),
    );
    _voiceId = voiceId;
  }

  Future<bool> enqueue(String text) async {
    if (_voiceId == null) return false;
    final clip = _Clip(text, _gen, _speed);
    _clips.add(clip);
    _jobs.add(clip);
    unawaited(_synthLoop());
    unawaited(_pump());
    return true;
  }

  Future<void> stop() async {
    _gen++;
    _jobs.clear();
    _clips.clear();
    _busy = false;
    _current = null;
    try {
      await _player?.stop();
    } catch (e) {
      debugPrint('SherpaTts stop: $e');
    }
  }

  Future<String> _nextPath() async {
    final dir = _dir ??= (await Directory('${(await _tempDir()).path}/sherpa_tts').create(recursive: true)).path;
    _slot = (_slot + 1) % _slots;
    return '$dir/clip_$_slot.wav';
  }

  Future<void> _synthLoop() async {
    if (_synthesizing) return;
    _synthesizing = true;
    try {
      while (_jobs.isNotEmpty) {
        final c = _jobs.removeAt(0);
        if (c.gen != _gen) continue;
        try {
          final path = await _nextPath();
          final seconds = await (await _synthesizer()).synth(c.text, speed: c.speed, outPath: path);
          if (c.gen == _gen) c.file.complete(seconds > 0 ? path : null);
        } catch (e) {
          if (c.gen == _gen) c.file.completeError(e);
        }
      }
    } finally {
      _synthesizing = false;
    }
  }

  /// Phát mẩu đầu hàng đợi khi nó đã tổng hợp xong.
  Future<void> _pump() async {
    if (_busy || _clips.isEmpty) return;
    _busy = true;
    final gen = _gen;
    final c = _clips.first;
    try {
      final path = await c.file.future;
      if (gen != _gen) return;
      if (path == null) {
        _finish(c); // mẩu không có chữ đọc được
        return;
      }
      final p = _ensurePlayer();
      await p.setFilePath(path);
      if (gen != _gen) return;
      _current = c;
      unawaited(p.play().catchError((Object e) => _failed(gen, c, e)));
    } catch (e) {
      _failed(gen, c, e);
    }
  }

  void _failed(int gen, _Clip c, Object e) {
    if (gen != _gen || !_clips.contains(c)) return;
    _clips.remove(c);
    _current = null;
    _busy = false;
    onError?.call('$e');
    unawaited(_pump());
  }

  void _finish(_Clip c) {
    _clips.remove(c);
    _current = null;
    _busy = false;
    onDone?.call();
    unawaited(_pump());
  }

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = _newPlayer();
    _stateSub = p.processingStateStream.listen((s) {
      final c = _current;
      if (s == ProcessingState.completed && c != null && _clips.isNotEmpty && identical(_clips.first, c)) {
        _finish(c);
      }
    });
    return _player = p;
  }

  Future<void> dispose() async {
    await stop();
    await _stateSub?.cancel();
    await _player?.dispose();
    _player = null;
    final s = _synth;
    _synth = null;
    if (s != null) (await s).dispose();
  }
}
