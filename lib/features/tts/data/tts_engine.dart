import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../l10n/l10n.dart';
import 'sherpa/sherpa_tts.dart';
import 'sherpa/sherpa_voices.dart';

/// Lỗi máy đọc, câu báo dễ hiểu cho người dùng.
class TtsException implements Exception {
  const TtsException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Một giọng đọc: của hệ điều hành, hoặc giọng sherpa-onnx đã tải ([sherpa]).
class TtsVoice {
  const TtsVoice(this.name, this.locale, {this.sherpa = false});

  /// Tên giọng của hệ thống, hoặc id giọng sherpa.
  final String name;
  final String locale;
  final bool sherpa;

  static const sherpaEngine = 'sherpa';

  Map<String, String> toMap() => {'name': name, 'locale': locale, if (sherpa) 'engine': sherpaEngine};

  /// Tên ngắn dễ đọc: "vi-vn-x-gft-local" → "gft (máy)".
  String get label {
    if (sherpa) return sherpaVoiceById(name)?.name ?? name;
    final local = name.contains('local');
    final net = name.contains('network');
    final m = RegExp(r'-x-([a-z0-9]+)').firstMatch(name);
    final id = m?.group(1) ?? name;
    return '$id${local
        ? ' · ${tr.voiceOnDevice}'
        : net
        ? ' · ${tr.voiceNeedsNetwork}'
        : ''}';
  }

  bool get isNetwork => name.contains('network');
}

/// Máy đọc của app, ghép hai nguồn giọng:
///
/// - Giọng của hệ điều hành (flutter_tts) — dùng khi máy có sẵn giọng của ngôn ngữ cần đọc.
/// - Giọng sherpa-onnx tải về ([SherpaTts]) — cho tiếng Việt khi máy không có giọng Việt,
///   hoặc khi người dùng chọn hẳn giọng này.
///
/// Cả hai đều ở chế độ xếp hàng: luôn để sẵn mẩu sau trong hàng đợi, nên giữa các câu
/// không có khoảng lặng và vẫn đọc tiếp được khi app ở nền / tắt màn hình.
/// Mỗi mẩu đọc xong gọi [onDone]; lỗi gọi [onError].
class TtsEngine {
  TtsEngine({SherpaVoiceManager? sherpaVoices, SherpaTts? sherpa})
    : sherpaVoices = sherpaVoices ?? sherpa?.voices ?? SherpaVoiceManager() {
    _sherpa = sherpa ?? SherpaTts(voices: this.sherpaVoices);
    _sherpa.onDone = () => onDone?.call();
    _sherpa.onError = (m) => onError?.call(m);
  }

  static const _locales = {'vi': 'vi-VN', 'zh': 'zh-CN', 'en': 'en-US'};

  /// Giọng sherpa-onnx đã tải / đang tải.
  final SherpaVoiceManager sherpaVoices;
  late final SherpaTts _sherpa;

  FlutterTts? _tts;
  Future<void>? _init;
  String? _language;
  final _hasLanguage = <String, bool>{};

  /// Đang đọc bằng giọng sherpa (không phải giọng hệ thống).
  bool _useSherpa = false;

  VoidCallback? onDone;
  void Function(String message)? onError;

  /// Giọng sherpa đang dùng, null nếu đang dùng giọng của máy.
  String? get activeSherpaVoice => _useSherpa ? _sherpa.voiceId : null;

  double? get clipProgress => _useSherpa ? _sherpa.clipProgress : null;

  Future<FlutterTts> _ready() async {
    await (_init ??= _create());
    return _tts!;
  }

  Future<void> _create() async {
    final tts = FlutterTts();
    try {
      await tts.awaitSpeakCompletion(false);
      await tts.setQueueMode(1); // QUEUE_ADD
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await tts.setSharedInstance(true);
      }
    } catch (e) {
      _init = null;
      throw TtsException(tr.errTtsStart);
    }
    tts.setCompletionHandler(() {
      if (!_useSherpa) onDone?.call();
    });
    tts.setErrorHandler((msg) {
      if (!_useSherpa) onError?.call('$msg');
    });
    _tts = tts;
  }

  /// Máy có giọng của [locale] không (hỏi hệ thống một lần).
  Future<bool> _systemHas(String locale) async {
    final known = _hasLanguage[locale];
    if (known != null) return known;
    var ok = false;
    try {
      final tts = await _ready();
      final r = await _safe(() => tts.isLanguageAvailable(locale));
      ok = r == true || r == 1;
    } on TtsException {
      ok = false;
    }
    return _hasLanguage[locale] = ok;
  }

  /// Chọn ngôn ngữ / giọng / tốc độ. [speed] 1.0 = bình thường.
  /// Trả về cảnh báo (vd. thiếu giọng tiếng Việt) hoặc null.
  ///
  /// Tiếng Việt, không chọn giọng riêng: dùng giọng của máy nếu có, không thì
  /// giọng sherpa đã tải (giọng đầu trong danh sách).
  Future<String?> configure({
    required String language,
    Map<String, String>? voice,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    String? warning;
    await sherpaVoices.init();
    if (voice?['engine'] == TtsVoice.sherpaEngine) {
      final id = voice!['name'] ?? '';
      if (sherpaVoices.isInstalled(id)) return _configureSherpa(id, speed);
      warning = tr.ttsSherpaVoiceMissing;
      voice = null;
    }
    final locale = _locales[language] ?? language;
    if (language == 'vi' && voice == null && !await _systemHas(locale)) {
      final installed = sherpaVoices.installed;
      if (installed.isNotEmpty) return _configureSherpa(installed.first.id, speed);
    }
    final w = await _configureSystem(language: language, voice: voice, speed: speed, pitch: pitch);
    return warning ?? w;
  }

  Future<String?> _configureSherpa(String id, double speed) async {
    // Bật cờ trước khi dừng: giọng máy báo "đọc xong" trong lúc dừng thì không còn được tính.
    final wasSystem = !_useSherpa;
    _useSherpa = true;
    if (wasSystem) await _stopSystem();
    try {
      await _sherpa.use(id, speed: speed);
    } catch (e) {
      _useSherpa = false;
      throw TtsException(tr.ttsSherpaLoadFailed('$e'));
    }
    return null;
  }

  Future<String?> _configureSystem({
    required String language,
    Map<String, String>? voice,
    required double speed,
    required double pitch,
  }) async {
    if (_useSherpa) await _sherpa.stop();
    _useSherpa = false;
    final tts = await _ready();
    String? warning;
    final locale = _locales[language] ?? language;
    if (_language != locale) {
      if (!await _systemHas(locale)) {
        warning = language == 'zh' ? tr.ttsNoChineseVoice : tr.ttsNoVietnameseVoice;
      } else {
        await _safe(() => tts.setLanguage(locale));
      }
      _language = locale;
    }
    if (voice != null && voice['name'] != null) await _safe(() => tts.setVoice(voice));
    // Android: 0.5 là tốc độ bình thường.
    final rate = speed * 0.5;
    await _safe(() => tts.setSpeechRate(rate.clamp(0.1, 1.5)));
    await _safe(() => tts.setPitch(pitch));
    return warning;
  }

  /// Lần [configure] sau đặt lại ngôn ngữ (bỏ giọng đã chọn trước đó).
  void resetLanguage() => _language = null;

  /// Thêm [text] vào cuối hàng đợi. Trả về false nếu máy đọc từ chối.
  Future<bool> enqueue(String text) async {
    if (_useSherpa) return _sherpa.enqueue(text);
    final tts = await _ready();
    final r = await _safe(() => tts.speak(text));
    return r == 1 || r == true;
  }

  /// Dừng và xoá hàng đợi.
  Future<void> stop() async {
    await _sherpa.stop();
    await _stopSystem();
  }

  Future<void> _stopSystem() async {
    final tts = _tts;
    if (tts == null) return;
    await _safe(tts.stop);
  }

  /// Các giọng của hệ thống cho [language] ('vi' / 'zh'), giọng trên máy trước.
  Future<List<TtsVoice>> voices(String language) async {
    final tts = await _ready();
    final raw = await _safe(() => tts.getVoices);
    final prefix = (_locales[language] ?? language).toLowerCase().split('-').first;
    final out = <TtsVoice>[];
    if (raw is List) {
      for (final v in raw.whereType<Map<Object?, Object?>>()) {
        final name = '${v['name'] ?? ''}';
        final locale = '${v['locale'] ?? ''}';
        if (name.isEmpty || !locale.toLowerCase().startsWith(prefix)) continue;
        out.add(TtsVoice(name, locale));
      }
    }
    out.sort((a, b) {
      final n = (a.isNetwork ? 1 : 0) - (b.isNetwork ? 1 : 0);
      return n != 0 ? n : a.name.compareTo(b.name);
    });
    return out;
  }

  Future<void> dispose() => _sherpa.dispose();

  /// Gọi lệnh máy đọc; lỗi nền tảng thì trả null thay vì làm sập app.
  Future<dynamic> _safe(Future<dynamic> Function() f) async {
    try {
      return await f();
    } catch (e) {
      debugPrint('TTS: $e');
      return null;
    }
  }
}
