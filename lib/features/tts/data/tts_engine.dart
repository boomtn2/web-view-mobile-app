import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Lỗi máy đọc, câu báo dễ hiểu cho người dùng.
class TtsException implements Exception {
  const TtsException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Một giọng đọc của máy.
class TtsVoice {
  const TtsVoice(this.name, this.locale);

  final String name;
  final String locale;

  Map<String, String> toMap() => {'name': name, 'locale': locale};

  /// Tên ngắn dễ đọc: "vi-vn-x-gft-local" → "gft (máy)".
  String get label {
    final local = name.contains('local');
    final net = name.contains('network');
    final m = RegExp(r'-x-([a-z0-9]+)').firstMatch(name);
    final id = m?.group(1) ?? name;
    return '$id${local
        ? ' · trên máy'
        : net
        ? ' · cần mạng'
        : ''}';
  }

  bool get isNetwork => name.contains('network');
}

/// Bọc máy đọc của hệ điều hành (flutter_tts) ở chế độ xếp hàng: luôn để sẵn
/// mẩu sau trong hàng đợi của máy đọc, nên giữa các câu không có khoảng lặng
/// và vẫn đọc tiếp được khi app ở nền / tắt màn hình.
///
/// Mỗi mẩu đọc xong gọi [onDone]; lỗi gọi [onError].
class TtsEngine {
  TtsEngine();

  static const _locales = {'vi': 'vi-VN', 'zh': 'zh-CN'};

  FlutterTts? _tts;
  Future<void>? _init;
  String? _language;

  VoidCallback? onDone;
  void Function(String message)? onError;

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
      throw const TtsException(
        'Không khởi động được máy đọc. Kiểm tra "Chuyển văn bản thành giọng nói" trong Cài đặt.',
      );
    }
    tts.setCompletionHandler(() => onDone?.call());
    tts.setErrorHandler((msg) => onError?.call('$msg'));
    _tts = tts;
  }

  /// Chọn ngôn ngữ / giọng / tốc độ. [speed] 1.0 = bình thường.
  /// Trả về cảnh báo (vd. thiếu giọng tiếng Việt) hoặc null.
  Future<String?> configure({
    required String language,
    Map<String, String>? voice,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    final tts = await _ready();
    String? warning;
    final locale = _locales[language] ?? language;
    if (_language != locale) {
      final available = await _safe(() => tts.isLanguageAvailable(locale));
      if (available == false || available == 0) {
        warning = language == 'zh'
            ? 'Máy chưa có giọng tiếng Trung, đang dùng giọng mặc định.'
            : 'Máy chưa có giọng tiếng Việt. Vào Cài đặt > Chuyển văn bản thành giọng nói để tải giọng.';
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
    final tts = await _ready();
    final r = await _safe(() => tts.speak(text));
    return r == 1 || r == true;
  }

  /// Dừng và xoá hàng đợi.
  Future<void> stop() async {
    final tts = _tts;
    if (tts == null) return;
    await _safe(tts.stop);
  }

  /// Các giọng của [language] ('vi' / 'zh'), giọng trên máy trước.
  Future<List<TtsVoice>> voices(String language) async {
    final tts = await _ready();
    final raw = await _safe(() => tts.getVoices);
    final prefix = (_locales[language] ?? language).toLowerCase().split('-').first;
    final out = <TtsVoice>[];
    if (raw is List) {
      for (final v in raw.whereType<Map>()) {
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
