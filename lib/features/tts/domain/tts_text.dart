/// Cắt văn bản chương thành các mẩu ngắn để đọc: mẩu ngắn thì máy đọc tạo
/// giọng gần như tức thì, và có thể xếp sẵn mẩu sau vào hàng đợi.
library;

/// Một mẩu để đọc. [paragraph] = -1 là tiêu đề chương.
class TtsChunk {
  const TtsChunk(this.paragraph, this.text);

  final int paragraph;
  final String text;
}

/// Độ dài tối đa một mẩu (ký tự). Câu dài hơn thì cắt ở dấu phẩy / khoảng trắng.
const int ttsMaxChunk = 200;

final _sentenceEnd = RegExp(r'[^.!?。！？…;；\n]*(?:[.!?。！？…;；]+["”’」』）)]*|\n|$)');
final _softBreak = RegExp(r'[,，、:：—–-]\s*');
final _space = RegExp(r'\s+');

/// Chia [title] + [paragraphs] thành các mẩu theo thứ tự đọc.
List<TtsChunk> chunkChapter(String title, List<String> paragraphs, {int maxLen = ttsMaxChunk}) {
  final out = <TtsChunk>[];
  void addAll(int p, String text) {
    for (final c in splitForSpeech(text, maxLen: maxLen)) {
      out.add(TtsChunk(p, c));
    }
  }

  if (title.trim().isNotEmpty) addAll(-1, title);
  for (var i = 0; i < paragraphs.length; i++) {
    addAll(i, paragraphs[i]);
  }
  return out;
}

/// Cắt một đoạn thành các câu, gộp câu ngắn lại để mỗi mẩu gần [maxLen].
List<String> splitForSpeech(String text, {int maxLen = ttsMaxChunk}) {
  final clean = text.replaceAll(_space, ' ').trim();
  if (clean.isEmpty || !_speakable(clean)) return const [];
  if (clean.length <= maxLen) return [clean];

  final pieces = <String>[];
  for (final m in _sentenceEnd.allMatches(clean)) {
    final s = m.group(0)!.trim();
    if (s.isEmpty) continue;
    if (s.length <= maxLen) {
      pieces.add(s);
    } else {
      pieces.addAll(_splitLong(s, maxLen));
    }
  }

  // Gộp các câu ngắn liền nhau cho đỡ ngắt quãng.
  final out = <String>[];
  var buf = '';
  for (final p in pieces) {
    if (buf.isEmpty) {
      buf = p;
    } else if (buf.length + 1 + p.length <= maxLen) {
      buf = '$buf $p';
    } else {
      out.add(buf);
      buf = p;
    }
  }
  if (buf.isNotEmpty) out.add(buf);
  return out;
}

List<String> _splitLong(String s, int maxLen) {
  final out = <String>[];
  var rest = s;
  while (rest.length > maxLen) {
    final window = rest.substring(0, maxLen);
    var cut = -1;
    for (final m in _softBreak.allMatches(window)) {
      if (m.end > maxLen ~/ 3) cut = m.end;
    }
    if (cut < 0) cut = window.lastIndexOf(' ') + 1;
    if (cut <= maxLen ~/ 4) cut = maxLen; // chữ Hán không có khoảng trắng
    out.add(rest.substring(0, cut).trim());
    rest = rest.substring(cut).trim();
  }
  if (rest.isNotEmpty) out.add(rest);
  return out;
}

/// Bỏ các dòng chỉ có ký hiệu (*** , ---) — máy đọc sẽ đọc lên rất khó nghe.
bool _speakable(String s) => s.runes.any((r) => _isLetterOrDigit(r));

bool _isLetterOrDigit(int r) =>
    (r >= 0x30 && r <= 0x39) ||
    (r >= 0x41 && r <= 0x5A) ||
    (r >= 0x61 && r <= 0x7A) ||
    r >= 0xC0 && !(r >= 0x2000 && r <= 0x2BFF) && !(r >= 0x3000 && r <= 0x303F) && !(r >= 0xFF00 && r <= 0xFF20);

/// Ngôn ngữ đọc cho văn bản: 'zh' nếu phần lớn là chữ Hán; 'en' nếu là chữ
/// Latinh gần như không có dấu tiếng Việt (ebook tiếng Anh chưa dịch); còn lại 'vi'.
String detectSpeechLanguage(Iterable<String> paragraphs) {
  var han = 0, latin = 0, vi = 0, seen = 0;
  for (final p in paragraphs) {
    for (final r in p.runes) {
      if (r >= 0x4E00 && r <= 0x9FFF) {
        han++;
      } else if ((r >= 0x41 && r <= 0x7A) || (r >= 0xC0 && r <= 0x1EFF)) {
        latin++;
        if (r >= 0xC0) vi++;
      }
    }
    if (++seen >= 20) break; // vài đoạn đầu là đủ
  }
  if (han > latin) return 'zh';
  // Tiếng Việt có dấu ở khoảng 1/4 số chữ cái; tiếng Anh gần như không có.
  if (latin >= 40 && vi < latin * 0.01) return 'en';
  return 'vi';
}
