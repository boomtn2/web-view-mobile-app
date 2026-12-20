import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';

/// Kiểu một tờ giấy: màu mặt, màu độ dày, có thớ hay không — lấy theo
/// bảng màu sáng/tối hiện tại.
enum PaperStyle {
  card,
  sunken,
  cinnabar,
  gold,
  jade,

  /// Chỉ độ dày và mép cắt, mặt trong suốt (lớp phủ lên ảnh).
  frame;

  Color face(PaperColors c) => switch (this) {
    card => c.pageLight,
    sunken => c.pageDeep,
    cinnabar => c.cinnabarDeep,
    gold => c.gold,
    jade => c.jade,
    frame => const Color(0x00000000),
  };

  Color edge(PaperColors c) => switch (this) {
    card || sunken || frame => c.edge,
    cinnabar => c.cinnabarEdge,
    gold => c.goldEdge,
    jade => c.jadeEdge,
  };

  bool get grain => this != frame;

  /// Đường chỉ mảnh bên trong (như khung triện), null = không có.
  Color? get neatline => switch (this) {
    cinnabar || jade => const Color(0x55FBF5E8),
    gold => const Color(0x663E2418),
    _ => null,
  };

  /// Màu chữ / biểu tượng đặt trên mặt giấy này.
  Color on(PaperColors c) => switch (this) {
    cinnabar || jade => c.core,
    gold => c.onGold,
    _ => c.ink,
  };
}

ExactAssetImage paperAsset(BuildContext context, String name, {double scale = 2}) {
  final theme = context.paper.isDark ? 'dark' : 'light';
  return ExactAssetImage('assets/paper/${theme}_$name.webp', scale: scale);
}

/// WebP 2x gồm mặt giấy 112×72 và 20 dp bóng mỗi cạnh. Chỉ co giãn
/// phần giữa, giữ nguyên góc và nét viền. Bóng không chiếm chỗ bố cục.
class _Sheet extends Decoration {
  const _Sheet(this.asset, this.fallback, this.radius);
  final ExactAssetImage asset;
  final Color fallback;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _SheetPainter(this, onChanged!);

  @override
  bool operator ==(Object other) =>
      other is _Sheet && asset == other.asset && fallback == other.fallback && radius == other.radius;

  @override
  int get hashCode => Object.hash(asset, fallback, radius);
}

class _SheetPainter extends BoxPainter {
  _SheetPainter(this.sheet, VoidCallback changed) : super(changed);
  final _Sheet sheet;
  late final image = DecorationImage(
    image: sheet.asset,
    centerSlice: const Rect.fromLTRB(28, 28, 124, 84),
    fit: BoxFit.fill,
    filterQuality: FilterQuality.low,
  ).createPainter(onChanged!);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final rect = offset & configuration.size!;
    if (rect.isEmpty) return;
    if (sheet.fallback.a > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(sheet.radius)),
        Paint()..color = sheet.fallback,
      );
    }
    if (rect.shortestSide >= 16) image.paint(canvas, rect.inflate(20), null, configuration);
  }

  @override
  void dispose() {
    image.dispose();
    super.dispose();
  }
}

/// Một tấm giấy cắt bọc [child].
class PaperSurface extends StatelessWidget {
  const PaperSurface({
    super.key,
    required this.child,
    this.style = PaperStyle.card,
    this.seed = 1,
    this.radius = 4,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final PaperStyle style;
  final int seed;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: style == PaperStyle.frame ? DecorationPosition.foreground : DecorationPosition.background,
    decoration: _Sheet(paperAsset(context, '${style.name}_${seed & 1}'), style.face(context.paper), radius),
    child: Padding(padding: padding, child: child),
  );
}

/// Nền trang giấy gạo: màu kem, thớ giấy, góc ấm tối dần.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, this.child, this.color});

  final Widget? child;

  /// Màu nền; mặc định là màu trang của bảng màu hiện tại.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (color != null && color != context.paper.page) return ColoredBox(color: color!, child: child);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: Image(
              image: paperAsset(context, 'page', scale: 1),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
              excludeFromSemantics: true,
              frameBuilder: (context, image, frame, _) => frame == null ? ColoredBox(color: context.paper.page) : image,
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}
