import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../l10n/l10n.dart';
import 'chatgpt_scripts.dart';
import 'translation_lines.dart';
import 'translator.dart';

export 'translator.dart' show TranslationProgress, TranslateException;

class ChatGptException extends TranslateException {
  const ChatGptException(super.message);
}

/// Dịch văn bản bằng giao diện web chatgpt.com chạy trong một
/// [InAppWebView] hiển thị (xem `ChatGptPanel`).
///
/// Không dùng API: app nhập chữ vào ô chat, bấm gửi rồi đọc câu trả lời,
/// giống như người dùng tự thao tác. Vì vậy cần đăng nhập chatgpt.com trong
/// WebView, và khi ChatGPT đổi giao diện thì có thể phải sửa selector trong
/// `chatgpt_scripts.dart`.
class ChatGptTranslator implements ChapterTranslator {
  ChatGptTranslator._();

  static final ChatGptTranslator instance = ChatGptTranslator._();

  static const String homeUrl = 'https://chatgpt.com/';

  /// Số ký tự tối đa gửi trong một lượt theo ngôn ngữ nguồn (chương dài sẽ
  /// được chia nhỏ). Chữ Hán dịch ra dài hơn nhiều nên mỗi lượt ít hơn.
  static const Map<String, int> maxCharsPerPart = {'vi': 3000, 'zh': 1500, 'en': 3000};
  static const Duration _partTimeout = Duration(minutes: 5);
  static const Duration _readyTimeout = Duration(seconds: 60);
  // Lâu hơn sendScript (tối đa ~4 lần x 13 giây).
  static const Duration _callTimeout = Duration(seconds: 90);

  /// Bản dịch đã có, theo URL chương.
  final Map<String, List<String>> _cache = {};

  InAppWebViewController? _controller;
  Completer<void>? _pageLoad;
  Future<void> _queue = Future.value();

  /// Đặt `true` khi WebView ChatGPT đang có trên màn hình.
  final ValueNotifier<bool> attached = ValueNotifier(false);

  @override
  List<String>? cached(String chapterUrl) => _cache[chapterUrl];

  @override
  void forget(String chapterUrl) => _cache.remove(chapterUrl);

  // --- Gắn với WebView ------------------------------------------------------

  void attach(InAppWebViewController controller) {
    _controller = controller;
    attached.value = true;
  }

  void detach(InAppWebViewController controller) {
    if (_controller != controller) return;
    _controller = null;
    attached.value = false;
    final load = _pageLoad;
    if (load != null && !load.isCompleted) {
      load.complete();
    }
  }

  void onLoadStop() {
    final load = _pageLoad;
    if (load != null && !load.isCompleted) load.complete();
  }

  // --- Dịch -----------------------------------------------------------------

  /// Dịch [paragraphs] của chương [chapterUrl]; [onProgress] nhận kết quả
  /// từng phần trong lúc ChatGPT đang viết. [isCancelled] trả về true để dừng.
  @override
  Future<List<String>> translateChapter(
    String chapterUrl,
    List<String> paragraphs, {
    String language = 'vi',
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  }) {
    final done = _cache[chapterUrl];
    if (done != null) return Future.value(done);

    final result = _queue.then((_) async {
      _checkCancelled(isCancelled);
      final again = _cache[chapterUrl];
      if (again != null) return again;
      // Chờ WebView ChatGPT gắn vào (khung vừa được dựng).
      for (var i = 0; i < 50 && !attached.value; i++) {
        _checkCancelled(isCancelled);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      _checkCancelled(isCancelled);
      final owner = _controller;
      late final List<String> translated;
      try {
        translated = await _translate(paragraphs, language, onProgress, isCancelled);
        _checkCancelled(isCancelled);
      } finally {
        if (owner != null && identical(owner, _controller) && (isCancelled?.call() ?? false)) {
          try {
            await _eval(stopReplyScript).timeout(const Duration(seconds: 1));
          } catch (_) {}
        }
      }
      _cache[chapterUrl] = translated;
      return translated;
    });
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<List<String>> _translate(
    List<String> paragraphs,
    String language,
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  ) async {
    final parts = splitIntoParts(paragraphs, maxCharsPerPart[language] ?? 3000);
    final prompt = TranslatePrompts.forLanguage(language);
    if (parts.isEmpty) return const [];

    // Mỗi chương một cuộc trò chuyện mới để ngữ cảnh không phình to.
    await _openNewChat(isCancelled);

    final out = <String>[];
    for (var i = 0; i < parts.length; i++) {
      _checkCancelled(isCancelled);
      final message = prosePrompt(prompt, parts[i], web: true);
      final text = await _ask(message, (partial) {
        onProgress?.call(
          TranslationProgress(
            part: i + 1,
            totalParts: parts.length,
            paragraphs: [...out, ...readProse(partial, parts[i].length, partial: true)],
          ),
        );
      }, isCancelled);
      out.addAll(readProse(text, parts[i].length));
      onProgress?.call(TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: List.of(out)));
    }
    return out;
  }

  InAppWebViewController _requireController() {
    final c = _controller;
    if (c == null) {
      throw ChatGptException(tr.errChatgptNotOpen);
    }
    return c;
  }

  Future<void> _openNewChat(bool Function()? isCancelled) async {
    final c = _requireController();
    final load = _pageLoad = Completer<void>();
    await _interruptible(
      c.loadUrl(urlRequest: URLRequest(url: WebUri(homeUrl))).timeout(_callTimeout, onTimeout: () {}),
      isCancelled,
    );
    await _interruptible(load.future.timeout(const Duration(seconds: 45), onTimeout: () {}), isCancelled);

    final end = DateTime.now().add(_readyTimeout);
    while (DateTime.now().isBefore(end)) {
      _checkCancelled(isCancelled);
      final s = await _interruptible(_state(), isCancelled);
      if (s['ready'] == true) return;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw ChatGptException(tr.errChatgptNoInput);
  }

  /// Gửi [message] và chờ ChatGPT trả lời xong.
  Future<String> _ask(String message, void Function(String partial) onPartial, bool Function()? isCancelled) async {
    final before = (await _interruptible(_state(), isCancelled))['assistantCount'] as int? ?? 0;
    _checkCancelled(isCancelled);
    final sent = await _interruptible(_eval(sendScript, {'text': message}), isCancelled);
    if (sent['ok'] != true) {
      throw ChatGptException(sent['error']?.toString() ?? tr.errSendFailed);
    }

    final end = DateTime.now().add(_partTimeout);
    var last = '';
    var stableTicks = 0;
    while (DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      _checkCancelled(isCancelled);
      final s = await _interruptible(_state(), isCancelled);
      final count = s['assistantCount'] as int? ?? 0;
      if (count <= before) continue;
      final failed = s['failed'] as String?;
      if (failed != null && failed.isNotEmpty) throw ChatGptException(failed.split('\n').first);

      final text = s['lastText'] as String? ?? '';
      if (text != last) {
        last = text;
        stableTicks = 0;
        onPartial(text);
      } else {
        stableTicks++;
      }
      // Xong khi không còn nút "Dừng" và chữ không đổi thêm ~2 giây.
      if (s['generating'] != true && text.isNotEmpty && stableTicks >= 2) {
        return text;
      }
    }
    if (last.isNotEmpty) return last;
    throw ChatGptException(tr.errChatgptTimeout);
  }

  // Release the serial queue even if the WebView stops answering platform calls.
  Future<T> _interruptible<T>(Future<T> task, bool Function()? cancelled) async {
    if (cancelled == null) return task;
    final abort = Completer<T>();
    final timer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!cancelled()) return;
      t.cancel();
      abort.completeError(ChatGptException(tr.translationCancelled));
    });
    try {
      return await Future.any([task, abort.future]);
    } finally {
      timer.cancel();
    }
  }

  void _checkCancelled(bool Function()? isCancelled) {
    if (isCancelled?.call() ?? false) {
      throw ChatGptException(tr.translationCancelled);
    }
  }

  Future<Map<String, dynamic>> _state() => _eval(stateScript);

  Future<Map<String, dynamic>> _eval(String body, [Map<String, dynamic> args = const {}]) async {
    // Không để lệnh gọi WebView treo mãi (trang bị kẹt) làm thanh dịch đứng ở "Đang mở ChatGPT...".
    final result = await _requireController()
        .callAsyncJavaScript(functionBody: body, arguments: args)
        .timeout(_callTimeout, onTimeout: () => throw ChatGptException(tr.errChatgptJs('timeout')));
    if (result == null || result.error != null) {
      throw ChatGptException(tr.errChatgptJs('${result?.error}'));
    }
    final v = result.value;
    if (v is! String) return const {};
    return Map<String, dynamic>.from(jsonDecode(v) as Map);
  }
}
