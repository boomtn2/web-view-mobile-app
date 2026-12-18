import 'dart:ui' show Rect;

/// Một khung chữ trên trang truyện tranh (bóng thoại, lời dẫn…).
///
/// [box] tính theo tỉ lệ cỡ ảnh (0..1) để vẽ đè đúng chỗ ở mọi cỡ hiển thị.
class ComicBubble {
  const ComicBubble({
    required this.id,
    required this.box,
    required this.source,
    this.confidence,
    this.vertical = false,
    this.fill = 0xFFFFFFFF,
    this.ink = 0xFF000000,
    this.busy = false,
    this.translation,
  });

  /// `<trang>.<khung>`, vd. `3.2`: khoá gửi đi dịch và nhận bản dịch về.
  final String id;
  final Rect box;

  /// Chữ gốc (OCR, hoặc bản Codex đã đọc lại từ ảnh).
  final String source;

  /// Độ tin cậy OCR (0..1); null khi máy không báo.
  final double? confidence;

  /// Chữ gốc viết dọc (truyện Nhật).
  final bool vertical;

  /// Màu nền quanh chữ (ARGB) để phủ lên chữ gốc, và màu chữ dịch tương phản.
  final int fill;
  final int ink;

  /// Nền quanh chữ loang lổ (chữ nằm trên tranh): phủ mờ thay vì tô đặc.
  final bool busy;

  /// Bản dịch; null = chưa dịch, '' = không cần dịch (hiệu ứng âm thanh, chữ rác…).
  final String? translation;

  ComicBubble copyWith({String? source, String? translation}) => ComicBubble(
    id: id,
    box: box,
    source: source ?? this.source,
    confidence: confidence,
    vertical: vertical,
    fill: fill,
    ink: ink,
    busy: busy,
    translation: translation ?? this.translation,
  );

  factory ComicBubble.fromJson(Map<String, dynamic> j) {
    final b = (j['box'] as List).map((e) => (e as num).toDouble()).toList();
    return ComicBubble(
      id: j['id'] as String,
      box: Rect.fromLTRB(b[0], b[1], b[2], b[3]),
      source: j['src'] as String? ?? '',
      confidence: (j['conf'] as num?)?.toDouble(),
      vertical: j['v'] == true,
      fill: j['fill'] as int? ?? 0xFFFFFFFF,
      ink: j['ink'] as int? ?? 0xFF000000,
      busy: j['busy'] == true,
      translation: j['t'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'box': [box.left, box.top, box.right, box.bottom].map((v) => double.parse(v.toStringAsFixed(5))).toList(),
    'src': source,
    'conf': ?confidence,
    if (vertical) 'v': true,
    'fill': fill,
    'ink': ink,
    if (busy) 'busy': true,
    't': ?translation,
  };
}

/// Chữ nhận diện được trên một trang (ảnh).
class ComicPageText {
  const ComicPageText({required this.url, required this.width, required this.height, required this.bubbles});

  final String url;

  /// Cỡ ảnh gốc (điểm ảnh).
  final int width;
  final int height;
  final List<ComicBubble> bubbles;

  double get aspectRatio => height == 0 ? 1 : width / height;

  ComicPageText withBubbles(List<ComicBubble> bubbles) =>
      ComicPageText(url: url, width: width, height: height, bubbles: bubbles);

  factory ComicPageText.fromJson(Map<String, dynamic> j) => ComicPageText(
    url: j['url'] as String,
    width: j['w'] as int,
    height: j['h'] as int,
    bubbles: [for (final b in j['bubbles'] as List) ComicBubble.fromJson(Map<String, dynamic>.from(b as Map))],
  );

  Map<String, dynamic> toJson() => {
    'url': url,
    'w': width,
    'h': height,
    'bubbles': [for (final b in bubbles) b.toJson()],
  };
}
