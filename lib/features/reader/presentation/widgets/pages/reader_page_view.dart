import 'package:material_ui/material_ui.dart';

import '../../../domain/reader_settings.dart';
import '../paginator.dart';
import 'page_common.dart';

/// Vẽ một trang đã chia. Dùng cùng [PageLayout] với bộ chia trang để chữ
/// nằm đúng như khi đo.
class ReaderPageView extends StatelessWidget {
  const ReaderPageView({
    super.key,
    required this.page,
    required this.layout,
    required this.geometry,
    required this.theme,
    required this.footerLeft,
    required this.footerRight,
    this.highlightParagraph,
  });

  /// Đoạn đang được đọc to (-1 = tiêu đề).
  final int? highlightParagraph;

  final TextPage page;
  final PageLayout layout;
  final PageGeometry geometry;
  final ReaderTheme theme;
  final String footerLeft;
  final String footerRight;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < page.blocks.length; i++) {
      final b = page.blocks[i];
      if (i > 0) children.add(SizedBox(height: layout.spacingAfter(page.blocks[i - 1])));
      final text = Text(
        b.text,
        style: b.isTitle ? layout.title : layout.body,
        textAlign: layout.align,
        textScaler: layout.scaler,
      );
      final hl = highlightParagraph;
      final lit = hl != null && (b.isTitle ? hl == -1 : b.paragraph == hl);
      children.add(
        lit
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(left: -10, right: -6, top: -2, bottom: -2, child: readingHighlight(theme)),
                  text,
                ],
              )
            : text,
      );
    }
    final footerStyle = TextStyle(fontSize: 12, color: theme.secondaryText);
    return ColoredBox(
      color: theme.background,
      child: Padding(
        padding: geometry.padding,
        child: DefaultTextStyle(
          style: layout.body,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRect(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ),
              SizedBox(
                height: geometry.footerHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(footerLeft, style: footerStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 12),
                    Text(footerRight, style: footerStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trang chờ khi kéo sang chương trước/sau.
class ChapterEdgePage extends StatelessWidget {
  const ChapterEdgePage({super.key, required this.theme, required this.label});

  final ReaderTheme theme;
  final String label;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: theme.background,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: theme.secondaryText)),
          const SizedBox(height: 12),
          Text(label, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    ),
  );
}
