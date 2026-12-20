import '../../../l10n/l10n.dart';
import 'translator.dart';

abstract class ApiTranslator implements ChapterTranslator {
  Future<String> request(Map<String, Object?> body, void Function(String) onPartial, [bool Function()? isCancelled]);

  /// API nhận ngữ cảnh dài; chỉ chia khi chương rất dài để mỗi lượt không
  /// chạy quá lâu. Chữ Hán dịch ra dài hơn nên mỗi lượt ít hơn.
  static const Map<String, int> maxCharsPerPart = {'vi': 12000, 'zh': 6000, 'en': 12000};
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
    final parts = splitIntoParts(paragraphs, maxCharsPerPart[language] ?? 12000);
    final prompt = TranslatePrompts.forLanguage(language);
    final out = <String>[];
    for (var i = 0; i < parts.length; i++) {
      if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
      final text = await request({'text': '$prompt\n\n${parts[i].join('\n\n')}'}, (partial) {
        onProgress?.call(
          TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: [...out, ...toParagraphs(partial)]),
        );
      }, isCancelled);
      if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
      out.addAll(toParagraphs(text));
      onProgress?.call(TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: List.of(out)));
    }
    return out;
  }
}
