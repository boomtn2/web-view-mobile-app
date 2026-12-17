// Phần dùng chung của các kiểu hiển thị trang: lề, vùng chạm, nền đoạn đang đọc.

import 'package:material_ui/material_ui.dart';

import '../../../domain/reader_settings.dart';

/// Lề trang và chiều cao dòng trạng thái dưới trang.
class PageGeometry {
  const PageGeometry({required this.padding, this.footerHeight = 28});

  final EdgeInsets padding;
  final double footerHeight;

  Size contentSize(Size page) => Size(page.width - padding.horizontal, page.height - padding.vertical - footerHeight);
}

/// Nền tô đoạn đang được đọc to.
Widget readingHighlight(ReaderTheme theme) => DecoratedBox(
  decoration: BoxDecoration(
    color: theme.text.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(4),
    border: Border(left: BorderSide(color: theme.secondaryText, width: 3)),
  ),
);

/// Vùng chạm trên màn hình đọc.
enum TapZone { previous, menu, next }

TapZone tapZoneFor(Offset pos, Size size, {required bool vertical}) {
  final r = vertical ? pos.dy / size.height : pos.dx / size.width;
  if (r < 0.3) return TapZone.previous;
  if (r > 0.7) return TapZone.next;
  return TapZone.menu;
}
