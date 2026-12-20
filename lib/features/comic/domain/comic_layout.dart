import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import '../../translate/data/translation_lines.dart';
import 'comic_text.dart';

/// Một dòng chữ máy OCR đọc được, toạ độ điểm ảnh trên trang.
class OcrLine {
  const OcrLine(this.box, this.text, {this.confidence});
  final Rect box;
  final String text;
  final double? confidence;

  OcrLine shift(double dy) => OcrLine(box.shift(Offset(0, dy)), text, confidence: confidence);

  /// Dòng dọc: cao hơn rộng nhiều và có từ hai chữ trở lên.
  bool get vertical => box.height > box.width * 1.8 && text.runes.length >= 2;

  /// Cỡ chữ ước lượng: bề ngang của dòng dọc, bề cao của dòng ngang.
  double get charSize => vertical ? box.width : box.height;
}

/// Khung chữ: các dòng gần nhau gộp lại (một bóng thoại / một lời dẫn).
class TextGroup {
  const TextGroup(this.box, this.text, {this.confidence, this.vertical = false});
  final Rect box;
  final String text;
  final double? confidence;
  final bool vertical;
}

// ---------------------------------------------------------------------------
// Ảnh dài (webtoon): cắt thành đoạn
// ---------------------------------------------------------------------------

/// Vùng cắt để OCR một trang [width]×[height].
///
/// Máy OCR thu nhỏ ảnh lớn trước khi đọc: ảnh webtoon dài (rộng 800, cao vài
/// nghìn điểm) bị thu nhỏ tới mức chữ còn vài điểm ảnh, không đọc được. Cắt
/// thành các đoạn gần vuông, chồng mép [overlap] để chữ nằm vắt qua chỗ cắt
/// vẫn trọn trong một đoạn.
List<Rect> ocrTiles(int width, int height) {
  final w = width.toDouble(), h = height.toDouble();
  if (h <= w * 2) return [Rect.fromLTWH(0, 0, w, h)];
  final tile = (w * 1.5).roundToDouble();
  final overlap = (w * 0.3).roundToDouble();
  final out = <Rect>[];
  for (var top = 0.0; ; top += tile - overlap) {
    if (top + tile >= h) {
      out.add(Rect.fromLTWH(0, math.max(0, h - tile), w, math.min(tile, h)));
      break;
    }
    out.add(Rect.fromLTWH(0, top, w, tile));
  }
  return out;
}

/// Gộp kết quả OCR các đoạn (đã đổi về toạ độ trang): dòng đọc trùng ở phần
/// chồng mép thì giữ bản dài hơn (bản kia thường bị cắt cụt ở mép đoạn).
List<OcrLine> mergeTileLines(List<OcrLine> lines) {
  final kept = <OcrLine>[];
  for (final l in [...lines]..sort((a, b) => b.text.length.compareTo(a.text.length))) {
    final dup = kept.any((k) {
      final i = k.box.intersect(l.box);
      if (i.width <= 0 || i.height <= 0) return false;
      final small = math.min(_area(k.box), _area(l.box));
      return small > 0 && _area(i) / small > 0.6;
    });
    if (!dup) kept.add(l);
  }
  return kept;
}

double _area(Rect r) => math.max(0, r.width) * math.max(0, r.height);

// ---------------------------------------------------------------------------
// Gộp dòng thành khung
// ---------------------------------------------------------------------------

/// Gộp các dòng gần nhau, cùng hướng, cùng cỡ chữ thành khung chữ.
///
/// Hai dòng ngang thuộc một khung khi khoảng cách dọc giữa chúng nhỏ hơn ~1
/// dòng chữ và chúng chồng lên nhau theo chiều ngang (hoặc tâm gần nhau, với
/// bóng thoại căn giữa). Dòng dọc thì ngược lại. Cỡ chữ chênh nhau quá nhiều
/// (tiêu đề to cạnh chú thích nhỏ) thì không gộp.
List<TextGroup> groupLines(List<OcrLine> lines) {
  final n = lines.length;
  final parent = List<int>.generate(n, (i) => i);
  int find(int i) => parent[i] == i ? i : parent[i] = find(parent[i]);

  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      if (_linked(lines[i], lines[j])) parent[find(i)] = find(j);
    }
  }
  final groups = <int, List<OcrLine>>{};
  for (var i = 0; i < n; i++) {
    groups.putIfAbsent(find(i), () => []).add(lines[i]);
  }

  final out = <TextGroup>[];
  for (final g in groups.values) {
    final vertical = g.where((l) => l.vertical).length * 2 > g.length;
    // Thứ tự đọc: dòng ngang trên → dưới; dòng dọc (Nhật) phải → trái.
    g.sort(
      (a, b) => vertical
          ? b.box.right.compareTo(a.box.right)
          : (a.box.top - b.box.top).abs() < a.charSize * 0.5
          ? a.box.left.compareTo(b.box.left)
          : a.box.top.compareTo(b.box.top),
    );
    var box = g.first.box;
    for (final l in g.skip(1)) {
      box = box.expandToInclude(l.box);
    }
    final confs = g.map((l) => l.confidence).whereType<double>().toList();
    out.add(
      TextGroup(
        box,
        joinLines(g.map((l) => l.text.trim())),
        confidence: confs.isEmpty ? null : confs.reduce(math.min),
        vertical: vertical,
      ),
    );
  }
  // Thứ tự đọc cả trang: trên → dưới (truyện Trung/Hàn cuộn dọc).
  out.sort((a, b) => a.box.top.compareTo(b.box.top));
  return out;
}

const stripAspectRatio = 1.4;

/// Truyện dải ngang: viền tối chạy dọc gần hết ảnh đánh dấu ranh giới ô.
/// Chỉ tách khi không có khung chữ nào vắt qua đường viền.
void orderStrip(List<TextGroup> groups, ByteData rgba, int width, int height, {bool rtl = false}) {
  if (groups.length < 2 || width < height * stripAspectRatio) return;
  final borders = <int>[];
  for (var x = 1; x < width - 1; x++) {
    var dark = 0;
    const samples = 64;
    for (var i = 0; i < samples; i++) {
      final offset = ((i * height ~/ samples) * width + x) * 4;
      if (rgba.getUint8(offset + 3) > 180 &&
          rgba.getUint8(offset) + rgba.getUint8(offset + 1) + rgba.getUint8(offset + 2) < 360) {
        dark++;
      }
      if (i + 1 - dark > 6) break;
    }
    if (dark >= samples - 6 && !groups.any((g) => g.box.left < x && g.box.right > x)) {
      borders.add(x);
    }
  }
  if (borders.isEmpty) return;
  final panels = <int, List<TextGroup>>{};
  for (final g in groups) {
    final panel = borders.indexWhere((x) => x > g.box.center.dx);
    (panels[panel < 0 ? borders.length : panel] ??= []).add(g);
  }
  final keys = panels.keys.toList()..sort();
  groups
    ..clear()
    ..addAll((rtl ? keys.reversed : keys).expand((key) => panels[key]!));
}

bool _linked(OcrLine a, OcrLine b) {
  if (a.vertical != b.vertical) return false;
  final sa = a.charSize, sb = b.charSize;
  final s = math.min(sa, sb);
  if (s <= 0 || math.max(sa, sb) / s > 1.8) return false;
  final ra = a.box, rb = b.box;
  if (!a.vertical) {
    final gap = math.max(ra.top, rb.top) - math.min(ra.bottom, rb.bottom);
    if (gap > s * 0.9) return false;
    final overlap = math.min(ra.right, rb.right) - math.max(ra.left, rb.left);
    final centers = (ra.center.dx - rb.center.dx).abs();
    return overlap > -s * 0.3 || centers < s;
  }
  final gap = math.max(ra.left, rb.left) - math.min(ra.right, rb.right);
  if (gap > s * 0.9) return false;
  final overlap = math.min(ra.bottom, rb.bottom) - math.max(ra.top, rb.top);
  return overlap > -s * 0.3 || (ra.center.dy - rb.center.dy).abs() < s;
}

final _cjk = RegExp(r'[　-鿿가-힯＀-￯]');

/// Nối các dòng: giữa hai chữ Hán / Hàn / Nhật thì không chèn dấu cách.
String joinLines(Iterable<String> parts) {
  final b = StringBuffer();
  for (final p in parts) {
    if (p.isEmpty) continue;
    if (b.isNotEmpty) {
      final last = b.toString().substring(b.length - 1);
      if (!(_cjk.hasMatch(last) && _cjk.hasMatch(p[0]))) b.write(' ');
    }
    b.write(p);
  }
  return b.toString();
}

// ---------------------------------------------------------------------------
// Lọc chữ không cần dịch
// ---------------------------------------------------------------------------

final _watermark = RegExp(
  r'(https?:|www\.|\.(com|net|org|cc|tv|me|top|xyz)\b|bzcdn|baozi|包子漫[画畫]|快看漫[画畫]|kuaikan|'
  r'[腾騰]讯动漫|騰訊動漫|哔哩哔哩|嗶哩嗶哩|bilibili|webtoon|naver|kakao|manhua|manga)',
  caseSensitive: false,
);
final _letters = RegExp(r'[\p{L}]', unicode: true);

/// Chữ không phải lời thoại: watermark, link, số trang, ký hiệu lẻ, một chữ
/// Latin đứng riêng (thường là OCR đọc nhầm nét vẽ).
bool isNoiseText(String text) {
  final t = text.trim();
  if (t.isEmpty || !_letters.hasMatch(t)) return true;
  if (_watermark.hasMatch(t)) return true;
  if (t.runes.length == 1 && !_cjk.hasMatch(t)) return true;
  return false;
}

/// Khung cần gửi ảnh cắt cho Codex đọc lại: OCR kém tin cậy, hoặc chữ rất to
/// mà đọc ra ít chữ (chữ cách điệu, viết tay, tiếng động vẽ tay) so với bề
/// ngang trang [pageWidth].
bool needsImageCheck(TextGroup g, {required double pageWidth, double threshold = 0.75}) {
  final c = g.confidence;
  if (c != null && c < threshold) return true;
  final size = g.vertical ? g.box.width : g.box.height;
  return g.text.runes.length <= 2 && size > pageWidth * 0.08;
}

// ---------------------------------------------------------------------------
// Dịch: chia lượt, yêu cầu, đọc kết quả
// ---------------------------------------------------------------------------

/// Chia các khung thành lượt dịch theo thứ tự đọc.
///
/// Lượt đầu nhỏ ([firstChars]) để trang đầu có bản dịch nhanh trong lúc các
/// lượt sau (lớn hơn, [maxChars]) chạy tiếp; mỗi lượt tối đa [maxImages] ảnh.
List<List<ComicBubble>> comicBatches(
  List<ComicBubble> bubbles, {
  Set<String> withImage = const {},
  int firstChars = 500,
  int maxChars = 3500,
  int maxImages = 16,
}) {
  final out = <List<ComicBubble>>[];
  var cur = <ComicBubble>[];
  var chars = 0, images = 0;
  for (final b in bubbles) {
    final limit = out.isEmpty ? firstChars : maxChars;
    final img = withImage.contains(b.id) ? 1 : 0;
    if (cur.isNotEmpty && (chars + b.source.length > limit || images + img > maxImages)) {
      out.add(cur);
      cur = [];
      chars = images = 0;
    }
    cur.add(b);
    chars += b.source.length;
    images += img;
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

const _languageNames = {'zh': 'tiếng Trung', 'ja': 'tiếng Nhật', 'ko': 'tiếng Hàn', 'en': 'tiếng Anh'};

/// Yêu cầu dịch một lượt. [imageOf]: id khung → số thứ tự ảnh cắt đính kèm (từ 1).
String buildComicPrompt(
  List<ComicBubble> bubbles, {
  required String sourceLanguage,
  bool compact = false,
  Map<String, int> imageOf = const {},
  Map<String, String> glossary = const {},
}) {
  final from = _languageNames[sourceLanguage] ?? 'ngôn ngữ gốc';
  final b = StringBuffer();
  if (compact) {
    b.writeln(
      'Dịch thoại truyện tranh $from sang tiếng Việt ngắn gọn, tự nhiên. Giữ mạch câu, xưng hô nhất quán, tên Trung dùng Hán Việt. Chữ rác, quảng cáo trả "t":"". Dịch hiệu ứng ngắn.',
    );
    if (imageOf.isNotEmpty) b.writeln('Với [ảnh N], ưu tiên đọc lại chữ ở ảnh đính kèm thứ N.');
  } else {
    b
      ..writeln('Dịch lời thoại truyện tranh $from sang tiếng Việt.')
      ..writeln(
        '- Văn phong truyện tranh: ngắn gọn, tự nhiên, đúng giọng nhân vật; xưng hô hợp ngữ cảnh '
        '(ta/ngươi, huynh/đệ, anh/em…). Tên người, địa danh, chiêu thức Trung Quốc: dùng Hán Việt.',
      )
      ..writeln(
        '- Bản dịch sẽ được in đè vào đúng khung chữ gốc nên phải gọn, không dài hơn cần thiết, không chú thích.',
      )
      ..writeln('- Đầu vào mỗi dòng: id<TAB>chữ OCR, theo thứ tự đọc. Các khung liền nhau thường là một câu nói tiếp.')
      ..writeln(
        '- Dòng có [ảnh N]: chữ OCR có thể sai. Hãy đọc chữ trong ảnh đính kèm thứ N (ảnh cắt đúng khung đó) rồi mới dịch.',
      )
      ..writeln(
        '- Khung không phải lời thoại / lời dẫn (watermark, chữ ký tác giả, số trang, chữ rác do OCR đọc nhầm nét vẽ): '
        'trả "t":"". Tiếng động (hiệu ứng âm thanh) thì dịch rất ngắn, vd "Rầm!".',
      );
  }
  b
    ..writeln(translationFormat)
    ..writeln('Không dùng Markdown.')
    ..writeln('Sau các dòng dịch, mỗi tên riêng mới thêm một dòng JSON: {"term":"<chữ gốc>","vi":"<tên dịch>"}');
  final source = bubbles.map((b) => b.source).join('\n');
  final relevant = glossary.entries.where((e) => e.key.isNotEmpty && source.contains(e.key)).take(150);
  if (relevant.isNotEmpty) {
    b.writeln('Bảng tên đã dùng ở các chương trước (bắt buộc dịch đúng như sau):');
    for (final e in relevant) {
      b.writeln('${e.key} = ${e.value}');
    }
  }
  b.writeln('---');
  for (final x in bubbles) {
    final img = imageOf[x.id];
    b.writeln('${x.id}\t${x.source.replaceAll(RegExp(r'\s+'), ' ').trim()}${img == null ? '' : ' [ảnh $img]'}');
  }
  return b.toString();
}

/// Kết quả một lượt dịch: bản dịch theo id khung và tên riêng mới.
class ComicReply {
  const ComicReply(this.translations, this.terms);
  final Map<String, String> translations;
  final Map<String, String> terms;
}

final _compactLine = RegExp(r'^\s*(\d+\.\d+)\s*\|(.*)$');

/// Đọc kết quả (cả khi đang viết dở: bỏ qua dòng chưa trọn). Chịu được dòng
/// có chữ thừa quanh JSON hoặc khối ```.
ComicReply parseComicReply(String text) {
  final translations = <String, String>{};
  final terms = <String, String>{};
  for (final raw in const LineSplitter().convert(text)) {
    final match = _compactLine.firstMatch(raw);
    if (match != null) {
      translations[match[1]!] = match[2]!.trim();
      continue;
    }
    final j = translationLine(raw);
    if (j == null) continue;
    final id = j['id'], t = j['t'], term = j['term'], vi = j['vi'];
    if (id != null && t is String) translations['$id'] = t.trim();
    if (term is String && vi is String && term.trim().isNotEmpty && vi.trim().isNotEmpty) {
      terms[term.trim()] = vi.trim();
    }
  }
  return ComicReply(translations, terms);
}
