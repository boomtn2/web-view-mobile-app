import 'translator.dart';

abstract class ApiTranslator implements ChapterTranslator {
  Future<String> request(Map<String, Object?> body, void Function(String) onPartial, [bool Function()? isCancelled]);

  /// API nhận ngữ cảnh dài; chỉ chia khi chương rất dài để mỗi lượt không
  /// chạy quá lâu. Chữ Hán dịch ra dài hơn nên mỗi lượt ít hơn.
  static const Map<String, int> maxCharsPerPart = {'vi': 12000, 'zh': 6000, 'en': 12000};
  final Map<String, List<String>> _cache = {};
  final Map<String, Future<List<String>>> _inflight = {};

  @override
  List<String>? cached(String chapterUrl) => _cache[chapterUrl];

  @override
  void forget(String chapterUrl) => _cache.remove(chapterUrl);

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
    return _inflight[chapterUrl] ??= _translate(paragraphs, language, onProgress, isCancelled)
        .then((result) => _cache[chapterUrl] = result)
        .whenComplete(() {
          _inflight.remove(chapterUrl);
        });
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
      final text = await request({'text': '$prompt\n\n${parts[i].join('\n\n')}'}, (partial) {
        onProgress?.call(
          TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: [...out, ...toParagraphs(partial)]),
        );
      }, isCancelled);
      out.addAll(toParagraphs(text));
      onProgress?.call(TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: List.of(out)));
    }
    return out;
  }
}
