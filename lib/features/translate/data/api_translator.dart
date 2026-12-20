import '../../../l10n/l10n.dart';
import 'translation_lines.dart';
import 'translator.dart';

abstract class ApiTranslator implements ChapterTranslator {
  Future<String> request(Map<String, Object?> body, void Function(String) onPartial, [bool Function()? isCancelled]);

  // Chừa chỗ cho JSONL và phần văn bản dài hơn sau khi dịch.
  static const Map<String, int> maxCharsPerPart = {'vi': 4000, 'zh': 1800, 'ja': 1800, 'ko': 2400, 'en': 4000};
  int get proseConcurrency => 2;
  final Map<String, List<String>> _cache = {};
  final _inflight = <String, ({Future<List<String>> future, bool Function()? cancelled})>{};

  @override
  List<String>? cached(String chapterUrl) => _cache[chapterUrl];

  @override
  void forget(String chapterUrl) {
    _cache.remove(chapterUrl);
    _inflight.remove(chapterUrl);
  }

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
    final old = _inflight[chapterUrl];
    if (old != null && !(old.cancelled?.call() ?? false)) return old.future;
    late final Future<List<String>> job;
    job = _translate(paragraphs, language, onProgress, isCancelled)
        .then((result) {
          if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
          if (result.isNotEmpty && identical(_inflight[chapterUrl]?.future, job)) _cache[chapterUrl] = result;
          return result;
        })
        .whenComplete(() {
          if (identical(_inflight[chapterUrl]?.future, job)) _inflight.remove(chapterUrl);
        });
    _inflight[chapterUrl] = (future: job, cancelled: isCancelled);
    return job;
  }

  Future<List<String>> _translate(
    List<String> paragraphs,
    String language,
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  ) async {
    final parts = splitIntoParts(paragraphs, maxCharsPerPart[language] ?? 4000, maxRows: 28);
    final prompt = TranslatePrompts.forLanguage(language);
    final out = <String>[];
    final ready = <int, List<String>>{};
    var next = 0, first = 0;
    var failed = false;
    bool stopped() => failed || (isCancelled?.call() ?? false);

    Future<void> worker() async {
      while (next < parts.length && !stopped()) {
        final i = next++;
        final part = parts[i];
        var shown = 0;
        for (var attempt = 0; ; attempt++) {
          final instructions = attempt == 0
              ? prompt
              : '$prompt\nLượt trước sai định dạng. Kiểm tra đủ từng id từ 1 đến ${part.length}, mỗi id đúng một lần.';
          final text = await request({'text': prosePrompt(instructions, part)}, (partial) {
            if (stopped() || i != first || onProgress == null) return;
            final rows = readProse(partial, part.length, partial: true);
            if (rows.length <= shown) return;
            shown = rows.length;
            onProgress(TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: [...out, ...rows]));
          }, stopped);
          if (stopped()) return;
          try {
            ready[i] = readProse(text, part.length);
            break;
          } on TranslateException {
            if (attempt > 0) rethrow;
          }
        }
        // Chỉ công bố phần đã hoàn tất liên tiếp từ đầu chương.
        while (ready.containsKey(first) && !stopped()) {
          out.addAll(ready.remove(first)!);
          first++;
          onProgress?.call(TranslationProgress(part: first, totalParts: parts.length, paragraphs: List.of(out)));
        }
      }
    }

    try {
      await Future.wait(List.generate(proseConcurrency, (_) => worker()), eagerError: true);
    } finally {
      failed = true;
    }
    if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
    return out;
  }
}
