import 'package:flutter/painting.dart';

/// Một khối chữ trên trang: tiêu đề, cả đoạn, hoặc một phần đoạn bị cắt
/// sang trang khác.
class PageBlock {
  const PageBlock(this.text, {this.isTitle = false, this.endsParagraph = true, this.paragraph = -1});

  final String text;
  final bool isTitle;

  /// Số thứ tự đoạn (-1 = tiêu đề), để khớp với đoạn đang nghe.
  final int paragraph;

  /// Khối kết thúc một đoạn (thì có khoảng cách đoạn phía sau).
  final bool endsParagraph;
}

/// Một trang đã chia. [startFraction]: vị trí đầu trang trong chương (0..1),
/// dùng để lưu và khôi phục chỗ đang đọc khi đổi cỡ chữ hay chế độ đọc.
class TextPage {
  const TextPage(this.blocks, this.startFraction);

  final List<PageBlock> blocks;
  final double startFraction;
}

/// Thông số bố cục cho việc chia trang và vẽ trang (phải giống nhau).
class PageLayout {
  const PageLayout({
    required this.body,
    required this.title,
    required this.align,
    required this.paragraphSpacing,
    required this.titleSpacing,
    required this.scaler,
  });

  final TextStyle body;
  final TextStyle title;
  final TextAlign align;
  final double paragraphSpacing;
  final double titleSpacing;
  final TextScaler scaler;

  double spacingAfter(PageBlock b) => b.isTitle ? titleSpacing : (b.endsParagraph ? paragraphSpacing : 0);
}

/// Chia [title] + [paragraphs] thành các trang cao tối đa [height], rộng [width].
/// Đoạn dài bị cắt đúng ranh giới dòng nên trang sau nối liền trang trước.
List<TextPage> paginate({
  required String title,
  required List<String> paragraphs,
  required double width,
  required double height,
  required PageLayout layout,
}) {
  final pages = <TextPage>[];
  if (width <= 0 || height <= 0) return pages;

  final totalChars = paragraphs.fold<int>(title.length, (n, p) => n + p.length).clamp(1, 1 << 31);
  var consumed = 0;
  var blocks = <PageBlock>[];
  var used = 0.0;
  var pageStart = 0;

  void flush() {
    if (blocks.isEmpty) return;
    pages.add(TextPage(blocks, pageStart / totalChars));
    blocks = [];
    used = 0;
    pageStart = consumed;
  }

  TextPainter painter(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: layout.align,
    textDirection: TextDirection.ltr,
    textScaler: layout.scaler,
  )..layout(maxWidth: width);

  void addText(String text, {required bool isTitle, int paragraph = -1}) {
    final style = isTitle ? layout.title : layout.body;
    var rest = text;
    while (rest.isNotEmpty) {
      // Khoảng cách sau khối trước (không tính ở đầu trang).
      final gap = blocks.isEmpty ? 0.0 : layout.spacingAfter(blocks.last);
      final avail = height - used - gap;
      final tp = painter(rest, style);
      if (tp.height <= avail) {
        blocks.add(PageBlock(rest, isTitle: isTitle, paragraph: paragraph));
        used += gap + tp.height;
        consumed += rest.length;
        tp.dispose();
        return;
      }
      // Đếm số dòng vừa chỗ còn lại.
      final lines = tp.computeLineMetrics();
      var fit = 0;
      var h = 0.0;
      while (fit < lines.length && h + lines[fit].height <= avail) {
        h += lines[fit].height;
        fit++;
      }
      if (fit == 0) {
        tp.dispose();
        if (blocks.isEmpty) {
          // Một dòng cũng không vừa trang trống (chữ quá to): đặt nguyên khối.
          blocks.add(PageBlock(rest, isTitle: isTitle, paragraph: paragraph));
          consumed += rest.length;
          flush();
          return;
        }
        flush();
        continue;
      }
      // Vị trí ký tự đầu dòng thứ [fit] → cắt tại đó.
      var cut = tp.getPositionForOffset(Offset(0, h + lines[fit].height / 2)).offset;
      tp.dispose();
      if (cut <= 0 || cut >= rest.length) cut = rest.length;
      final head = rest.substring(0, cut).trimRight();
      blocks.add(PageBlock(head, isTitle: isTitle, endsParagraph: cut >= rest.length, paragraph: paragraph));
      consumed += cut;
      rest = rest.substring(cut).trimLeft();
      flush();
    }
  }

  if (title.isNotEmpty) addText(title, isTitle: true);
  for (var i = 0; i < paragraphs.length; i++) {
    addText(paragraphs[i], isTitle: false, paragraph: i);
  }
  flush();
  return pages;
}

/// Trang chứa vị trí [fraction] trong chương.
int pageForFraction(List<TextPage> pages, double fraction) {
  if (pages.isEmpty) return 0;
  if (fraction >= 0.999) return pages.length - 1;
  var i = 0;
  while (i + 1 < pages.length && pages[i + 1].startFraction <= fraction + 1e-9) {
    i++;
  }
  return i;
}

/// Trang đầu tiên có đoạn [paragraph] (-1 = tiêu đề); không thấy thì trang gần nhất phía trước.
int pageOfParagraph(List<TextPage> pages, int paragraph) {
  var best = 0;
  for (var i = 0; i < pages.length; i++) {
    final blocks = pages[i].blocks;
    if (blocks.isEmpty) continue;
    if (blocks.any((b) => (b.isTitle ? -1 : b.paragraph) == paragraph)) return i;
    if ((blocks.first.isTitle ? -1 : blocks.first.paragraph) > paragraph) break;
    best = i;
  }
  return best;
}

/// Đoạn đầu tiên bắt đầu trên trang [page] (khối đầu là đoạn nối từ trang trước thì lấy đoạn đó).
int firstParagraphOfPage(List<TextPage> pages, int page) {
  if (page < 0 || page >= pages.length || pages[page].blocks.isEmpty) return -1;
  final b = pages[page].blocks.first;
  return b.isTitle ? -1 : b.paragraph;
}
