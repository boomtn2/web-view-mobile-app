import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';

/// Thớ giấy: một ô 256×256 trong suốt gồm vệt loang, sợi giấy và đốm nhỏ,
/// lát kín mọi mặt giấy. Vẽ một lần, dùng lại mãi.
abstract final class PaperGrain {
  static const _size = 256.0;
  static const _scale = 2.0; // vẽ ở 2x cho nét mảnh

  static final ui.Image image = _build();

  static ui.Image _build() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(_scale);
    final r = math.Random(7);
    const s = _size;
    const u = s / 100;

    // Vệt loang mềm (sáng / tối), vẽ lặp quanh mép để ô liền mạch.
    void wrapped(double x, double y, double extent, void Function(double dx, double dy) draw) {
      for (final dx in const [-s, 0.0, s]) {
        if (x + dx < -extent || x + dx > s + extent) continue;
        for (final dy in const [-s, 0.0, s]) {
          if (y + dy < -extent || y + dy > s + extent) continue;
          draw(dx, dy);
        }
      }
    }

    for (var i = 0; i < 40; i++) {
      final x = r.nextDouble() * s, y = r.nextDouble() * s;
      final rad = (8 + r.nextDouble() * 22) * u;
      final light = r.nextBool();
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [light ? const Color(0x18FBF6EA) : const Color(0x12B08A55), const Color(0x00000000)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rad));
      wrapped(x, y, rad + 1, (dx, dy) {
        c.save();
        c.translate(x + dx, y + dy);
        c.drawCircle(Offset.zero, rad, paint);
        c.restore();
      });
    }

    // Sợi giấy: đường cong ngắn, 55% sáng.
    final fibres = (s * s / 520 * 1.4).round();
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < fibres; i++) {
      final x = r.nextDouble() * s, y = r.nextDouble() * s;
      final len = (0.5 + r.nextDouble() * 1.7) * u;
      final a = r.nextDouble() * math.pi;
      final dx = math.cos(a) * len, dy = math.sin(a) * len;
      final bend = (r.nextDouble() - 0.5) * 0.6;
      final light = r.nextDouble() < 0.55;
      p
        ..strokeWidth = (0.05 + r.nextDouble() * 0.09) * u
        ..color = light
            ? Color.fromRGBO(253, 249, 240, 0.18 + r.nextDouble() * 0.3)
            : Color.fromRGBO(150, 112, 70, 0.08 + r.nextDouble() * 0.14);
      wrapped(x, y, len + 1, (ox, oy) {
        final sx = x + ox, sy = y + oy;
        c.drawPath(
          Path()
            ..moveTo(sx, sy)
            ..quadraticBezierTo(sx + dx / 2 - dy * bend, sy + dy / 2 + dx * bend, sx + dx, sy + dy),
          p,
        );
      });
    }

    // Đốm.
    final speck = Paint();
    for (var i = 0; i < fibres ~/ 3; i++) {
      speck.color = Color.fromRGBO(110, 72, 44, 0.05 + r.nextDouble() * 0.12);
      c.drawCircle(Offset(r.nextDouble() * s, r.nextDouble() * s), 0.12 * u, speck);
    }

    final px = (_size * _scale).toInt();
    final picture = rec.endRecording();
    final tile = picture.toImageSync(px, px);
    picture.dispose();
    return tile;
  }

  /// Shader lát ô thớ giấy ở kích thước logic.
  static Shader shader([Offset origin = Offset.zero]) {
    final m = Matrix4.identity()
      ..translateByDouble(origin.dx, origin.dy, 0, 1)
      ..scaleByDouble(1 / _scale, 1 / _scale, 1, 1);
    return ImageShader(image, TileMode.repeated, TileMode.repeated, m.storage);
  }
}

/// Đường viền "cắt tay": góc bo không đều và mép hơi run.
abstract final class PaperCut {
  static final _cache = <(double, double, int, double, double), Path>{};

  static Path path(Size size, {int seed = 1, double radius = 4, double wobble = 0.5}) {
    final key = (size.width, size.height, seed, radius, wobble);
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length >= 256) _cache.remove(_cache.keys.first);

    final r = math.Random(seed);
    double rad() => radius * (0.7 + r.nextDouble() * 0.7);
    final rrect = RRect.fromLTRBAndCorners(
      0,
      0,
      size.width,
      size.height,
      topLeft: Radius.circular(rad()),
      topRight: Radius.circular(rad()),
      bottomRight: Radius.circular(rad()),
      bottomLeft: Radius.circular(rad()),
    );
    var path = Path()..addRRect(rrect);
    if (wobble > 0 && size.shortestSide > 8) {
      // Lấy mẫu chu vi mỗi ~7px, đẩy theo pháp tuyến một nhiễu nhỏ.
      final out = Path();
      for (final m in path.computeMetrics()) {
        final n = math.max(8, (m.length / 7).round());
        var phase = r.nextDouble() * 10;
        for (var i = 0; i <= n; i++) {
          final t = m.getTangentForOffset(m.length * i / n)!;
          phase += 0.9 + r.nextDouble() * 0.4;
          final d = (math.sin(phase) * 0.6 + (r.nextDouble() - 0.5) * 0.8) * wobble;
          final normal = Offset(-t.vector.dy, t.vector.dx);
          final pt = t.position + normal * d;
          i == 0 ? out.moveTo(pt.dx, pt.dy) : out.lineTo(pt.dx, pt.dy);
        }
        out.close();
      }
      path = out;
    }
    return _cache[key] = path;
  }
}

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

/// Vẽ một tờ giấy cắt: bóng đổ rộng, bóng tiếp xúc, độ dày, mặt có thớ,
/// viền sáng chỉ ở cạnh trên-trái và nét mép cắt nâu sẫm.
class PaperSurfacePainter extends CustomPainter {
  const PaperSurfacePainter({
    required this.style,
    required this.colors,
    this.lift = 1,
    this.pressed = 0,
    this.seed = 1,
    this.radius = 4,
    this.wobble = 0.5,
    this.thickness = 2,
    this.shadows = true,
  });

  final PaperStyle style;
  final PaperColors colors;

  /// false: chỉ vẽ mặt, viền sáng và mép cắt (lớp phủ lên ảnh).
  final bool shadows;

  /// Độ cao so với lớp dưới: 0 = dán sát, 1 = thẻ, 2 = tờ nổi.
  final double lift;

  /// 0..1: tờ giấy bị ấn xuống bằng chính độ dày của nó.
  final double pressed;
  final int seed;
  final double radius;
  final double wobble;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final path = PaperCut.path(size, seed: seed, radius: radius, wobble: wobble);
    final up = (1 - pressed).clamp(0.0, 1.0);
    final e = lift * up;

    // Bóng đổ rộng về phía xa nguồn sáng (sáng từ trên-trái).
    if (shadows) _paintShadows(canvas, size, path, up, e);

    // Mặt giấy.
    _paintFace(canvas, size, path);
  }

  void _paintShadows(Canvas canvas, Size size, Path path, double up, double e) {
    // Độ nhám dưới 1 px bị làm mờ trong bóng. Giữ đường cắt thật cho mép giấy.
    final shadow = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    if (e > 0) {
      canvas.drawRRect(
        shadow.shift(Offset(4 * e, 7 * e)),
        Paint()
          ..color = colors.shadow.withValues(alpha: 0.2)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 4 * e),
      );
    }
    // Bóng tiếp xúc: chặt, đậm, luôn còn.
    final contact = Offset(0.6 + 1.2 * up, 1 + 1.8 * up);
    canvas.drawRRect(
      shadow.shift(contact),
      Paint()
        ..color = colors.shadow.withValues(alpha: 0.38)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1 + up),
    );
    // Độ dày: bản sao tối hơn của mặt, lệch xuống-phải.
    final t = thickness * up;
    if (t > 0.1) {
      final side = path.shift(Offset(t * 0.5, t));
      canvas.drawPath(side, Paint()..color = style.edge(colors));
      canvas.drawPath(
        side,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colors.cut.withValues(alpha: 0.7),
      );
    }
  }

  void _paintFace(Canvas canvas, Size size, Path path) {
    canvas.drawPath(path, Paint()..color = style.face(colors));
    canvas.save();
    canvas.clipPath(path);
    if (style.grain) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = PaperGrain.shader(Offset(seed * 37.0, seed * 53.0))
          ..color = Color.fromRGBO(0, 0, 0, colors.grain),
      );
    }
    // Viền sáng: phần mặt trừ đi chính nó dịch theo hướng sáng → mép trên-trái.
    final lit = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(4))
      ..addPath(path, const Offset(1.2, 1.2));
    canvas.drawPath(lit, Paint()..color = colors.lit);
    canvas.restore();

    final neat = style.neatline;
    if (neat != null && size.shortestSide > 20) {
      canvas.drawRRect(
        RRect.fromRectAndRadius((Offset.zero & size).deflate(3.5), Radius.circular(math.max(0, radius - 2))),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = neat,
      );
    }

    // Mép cắt: nét nâu sẫm 1px.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round
        ..color = colors.cut.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(PaperSurfacePainter old) =>
      old.style != style ||
      old.colors != colors ||
      old.lift != lift ||
      old.pressed != pressed ||
      old.seed != seed ||
      old.radius != radius ||
      old.wobble != wobble ||
      old.thickness != thickness ||
      old.shadows != shadows;
}

/// Một tấm giấy cắt bọc [child].
class PaperSurface extends StatelessWidget {
  const PaperSurface({
    super.key,
    required this.child,
    this.style = PaperStyle.card,
    this.lift = 1,
    this.seed = 1,
    this.radius = 4,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final PaperStyle style;
  final double lift;
  final int seed;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PaperSurfacePainter(style: style, colors: context.paper, lift: lift, seed: seed, radius: radius),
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
    final c = context.paper;
    return CustomPaint(painter: _PageBackgroundPainter(color ?? c.page, c), isComplex: true, child: child);
  }
}

class _PageBackgroundPainter extends CustomPainter {
  const _PageBackgroundPainter(this.color, this.colors);

  final Color color;
  final PaperColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = color);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = PaperGrain.shader()
        ..color = Color.fromRGBO(0, 0, 0, colors.grain),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.5),
          radius: 1.3,
          colors: [
            const Color(0x00000000),
            colors.shadow.withValues(alpha: colors.isDark ? 0.4 : 0.12),
          ],
          stops: const [0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_PageBackgroundPainter old) => old.color != color || old.colors != colors;
}
