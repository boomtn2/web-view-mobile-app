import 'dart:async';
import 'dart:isolate';

import 'package:piper_phonemize/piper_phonemize.dart' as piper;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../../domain/prosody.dart';
import '../../domain/vi_normalizer.dart';
import 'audio_trim.dart';
import 'sherpa_voices.dart';

/// Tổng hợp giọng nói trong một isolate riêng để không làm giật giao diện:
/// giọng Piper bằng sherpa-onnx.
/// Mỗi lần chỉ gửi một yêu cầu; isolate giữ mô hình đã nạp.
class SherpaSynthWorker {
  SherpaSynthWorker._() {
    _inbox.listen(_onReply);
  }

  static Future<SherpaSynthWorker> start() async {
    final w = SherpaSynthWorker._();
    w._isolate = await Isolate.spawn(_workerMain, w._inbox.sendPort, debugName: 'sherpa-tts');
    w._send = await w._ready.future;
    return w;
  }

  final _inbox = ReceivePort();
  final _ready = Completer<SendPort>();
  late final Isolate _isolate;
  late final SendPort _send;
  final _pending = <int, Completer<Object?>>{};
  int _ids = 0;

  void _onReply(Object? m) {
    if (m is SendPort) {
      if (!_ready.isCompleted) _ready.complete(m);
      return;
    }
    if (m is! Map) return;
    final c = _pending.remove(m['id']);
    if (c == null) return;
    if (m['ok'] == true) {
      c.complete(m['result']);
    } else {
      c.completeError(SherpaSynthException('${m['error']}'));
    }
  }

  Future<Object?> _call(String op, Map<String, Object?> args) {
    final id = ++_ids;
    final c = Completer<Object?>();
    _pending[id] = c;
    _send.send({'id': id, 'op': op, ...args});
    return c.future;
  }

  /// Nạp mô hình (bỏ qua nếu đã nạp đúng mô hình này với cùng [prosody]).
  Future<void> load(
    SherpaModelFiles files, {
    required String espeakDir,
    SherpaProsody prosody = const SherpaProsody(),
  }) => _call('load', {
    'model': files.model,
    'tokens': files.tokens,
    'voice': files.espeakVoice,
    'espeak': espeakDir,
    'noise': prosody.noiseScale,
    'noiseW': prosody.noiseScaleW,
    'expressive': prosody.expressive,
  });

  /// Đọc [text] ra file WAV [outPath]. Trả về số giây âm thanh (0 = không có gì để đọc).
  Future<double> synth(String text, {required double speed, required String outPath}) async {
    final r = await _call('synth', {'text': text, 'speed': speed, 'out': outPath});
    return (r as num?)?.toDouble() ?? 0;
  }

  void dispose() {
    for (final c in _pending.values) {
      c.completeError(const SherpaSynthException('disposed'));
    }
    _pending.clear();
    _send.send({'id': 0, 'op': 'dispose'});
    _inbox.close();
    _isolate.kill(priority: Isolate.beforeNextEvent);
  }
}

class SherpaSynthException implements Exception {
  const SherpaSynthException(this.message);
  final String message;

  @override
  String toString() => message;
}

void _workerMain(SendPort out) {
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  var bound = false;
  String? espeak;
  String? loaded;
  var voice = 'vi';
  var expressive = false;
  sherpa.OfflineTts? tts;

  void freeModels() {
    tts?.free();
    tts = null;
    loaded = null;
  }

  inbox.listen((msg) {
    if (msg is! Map) return;
    final id = msg['id'];
    try {
      switch (msg['op']) {
        case 'load':
          final model = msg['model'] as String;
          final noise = (msg['noise'] as num?)?.toDouble() ?? 0.667;
          final noiseW = (msg['noiseW'] as num?)?.toDouble() ?? 0.8;
          final key = '$model|$noise|$noiseW';
          if (!bound) {
            sherpa.initBindings();
            piper.initBindings();
            bound = true;
          }
          final dir = msg['espeak'] as String;
          if (espeak != dir) {
            if (piper.PiperPhonemize.initialize(dir) < 0) {
              throw const SherpaSynthException('espeak-ng');
            }
            espeak = dir;
          }
          if (loaded != key || tts == null) {
            freeModels();
            tts = sherpa.OfflineTts(
              sherpa.OfflineTtsConfig(
                model: sherpa.OfflineTtsModelConfig(
                  vits: sherpa.OfflineTtsVitsModelConfig(
                    model: model,
                    tokens: msg['tokens'] as String,
                    noiseScale: noise,
                    noiseScaleW: noiseW,
                  ),
                  numThreads: 2,
                ),
              ),
            );
            loaded = key;
          }
          voice = msg['voice'] as String? ?? 'vi';
          expressive = msg['expressive'] == true;
          out.send({'id': id, 'ok': true});
        case 'synth':
          // Mọi giọng ở đây đều tiếng Việt: đổi số, ngày giờ, viết tắt, từ tiếng Anh thành chữ.
          final raw = msg['text'] as String;
          final text = normalizeVietnamese(raw);
          // Nhấn nhá: tốc độ, quãng nghỉ theo câu (dấu câu của văn bản gốc).
          final prosody = expressive ? prosodyFor(raw) : null;
          final speed = (msg['speed'] as num).toDouble() * (prosody?.speed ?? 1);
          final path = msg['out'] as String;
          final engine = tts;
          if (engine == null) throw const SherpaSynthException('Chưa nạp giọng');
          final phonemes = piper.PiperPhonemize.phonemize(text, voice: voice).where((s) => s.isNotEmpty).toList();
          if (phonemes.isEmpty) {
            out.send({'id': id, 'ok': true, 'result': 0.0});
            return;
          }
          final audio = engine.generateWithConfig(
            text: '',
            config: sherpa.OfflineTtsGenerationConfig(phonemeCodepoints: phonemes, speed: speed),
          );
          if (audio.samples.isEmpty || audio.sampleRate <= 0) {
            throw const SherpaSynthException('Không tạo được âm thanh');
          }
          // Bỏ khoảng lặng thừa ở hai đầu mẩu để các câu nối liền nhau.
          var samples = trimSilence(audio.samples, audio.sampleRate);
          if (prosody != null) samples = padSilence(samples, audio.sampleRate, prosody.pause);
          if (!sherpa.writeWave(filename: path, samples: samples, sampleRate: audio.sampleRate)) {
            throw const SherpaSynthException('Không ghi được file âm thanh');
          }
          out.send({'id': id, 'ok': true, 'result': samples.length / audio.sampleRate});
        case 'dispose':
          freeModels();
          inbox.close();
      }
    } catch (e) {
      out.send({'id': id, 'ok': false, 'error': '$e'});
    }
  });
}
