/// Phần chung của các máy dịch chương (ChatGPT web, Codex Host, Mirai API).
library;

class TranslateException implements Exception {
  const TranslateException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Máy dịch người dùng chọn.
enum TranslateEngine {
  codex('Codex Host'),
  mirai('Mirai API'),
  chatgpt('ChatGPT web');

  const TranslateEngine(this.label);
  final String label;
}

/// Tiến trình dịch một chương.
class TranslationProgress {
  const TranslationProgress({required this.part, required this.totalParts, required this.paragraphs});

  /// Phần đang dịch (tính từ 1).
  final int part;
  final int totalParts;

  /// Các đoạn đã dịch đến lúc này (kể cả phần đang được viết dở).
  final List<String> paragraphs;
}

/// Một máy dịch chương: có bộ nhớ đệm theo URL chương.
abstract interface class ChapterTranslator {
  List<String>? cached(String chapterUrl);

  void forget(String chapterUrl);

  /// Dịch [paragraphs] của chương [chapterUrl]; [onProgress] nhận kết quả
  /// từng phần trong lúc đang dịch. [isCancelled] trả về true để dừng.
  Future<List<String>> translateChapter(
    String chapterUrl,
    List<String> paragraphs, {
    String language = 'vi',
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  });
}

/// Yêu cầu gửi kèm văn bản, theo ngôn ngữ nguồn ('vi' là bản convert Hán
/// Việt, 'zh' là tiếng Trung, 'en' là tiếng Anh / ngoại ngữ khác). Người dùng sửa được trong màn hình đọc.
abstract final class TranslatePrompts {
  static final Map<String, String> prompts = {
    'vi':
        'Bạn là biên tập viên truyện dịch. Văn bản dưới đây là bản convert '
        'Hán Việt từ truyện tiếng Trung, câu cú còn lủng củng. Hãy biên tập lại '
        'thành tiếng Việt tự nhiên, mượt mà, đúng văn phong truyện; giữ nguyên '
        'nội dung, tên riêng, không thêm bớt tình tiết; chọn xưng hô phù hợp '
        'ngữ cảnh. Giữ nguyên cách chia đoạn (mỗi đoạn một dòng). Chỉ trả về '
        'văn bản đã biên tập, không giải thích, không thêm tiêu đề.',
    'zh':
        'Bạn là dịch giả truyện Trung Quốc. Hãy dịch đoạn truyện tiếng Trung '
        'dưới đây sang tiếng Việt tự nhiên, mượt mà, đúng văn phong truyện. '
        'Tên người, địa danh, chiêu thức, cảnh giới giữ theo âm Hán Việt; chọn '
        'xưng hô phù hợp ngữ cảnh; không thêm bớt tình tiết. Giữ nguyên cách '
        'chia đoạn (mỗi đoạn một dòng). Chỉ trả về bản dịch, không giải thích, '
        'không thêm tiêu đề.',
    'en':
        'Bạn là dịch giả văn học. Hãy dịch đoạn văn dưới đây (tiếng Anh hoặc '
        'ngoại ngữ khác) sang tiếng Việt tự nhiên, mượt mà, đúng văn phong của '
        'tác phẩm; giữ nguyên tên riêng, không thêm bớt nội dung. Giữ nguyên '
        'cách chia đoạn (mỗi đoạn một dòng). Chỉ trả về bản dịch, không giải '
        'thích, không thêm tiêu đề.',
  };

  static String forLanguage(String language) => prompts[language] ?? prompts['vi']!;
}

/// Chia các đoạn thành nhiều phần, mỗi phần tối đa khoảng [maxChars] ký tự
/// (không cắt giữa đoạn, trừ khi một đoạn tự nó đã dài hơn [maxChars]).
List<List<String>> splitIntoParts(List<String> paragraphs, int maxChars) {
  final parts = <List<String>>[];
  var current = <String>[];
  var size = 0;
  for (final p in paragraphs) {
    if (current.isNotEmpty && size + p.length > maxChars) {
      parts.add(current);
      current = [];
      size = 0;
    }
    current.add(p);
    size += p.length + 2;
  }
  if (current.isNotEmpty) parts.add(current);
  return parts;
}

/// Tách câu trả lời thành các đoạn.
List<String> toParagraphs(String text) =>
    text.split(RegExp(r'\n+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
