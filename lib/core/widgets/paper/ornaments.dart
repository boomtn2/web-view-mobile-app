import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';
import 'paper_surface.dart';

/// Mây lành (祥云) cắt giấy hai lớp, có nét cuộn mây bên trong.
class CloudScroll extends StatelessWidget {
  const CloudScroll({
    super.key,
    this.width = 64,
    this.color,
    this.inner = const Color(0xFFE9C27A),
    this.curl,
    this.flip = false,
  });

  final double width;
  final Color? color;
  final Color inner;
  final Color? curl;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    final c = context.paper;
    final box = SizedBox(
      width: width,
      height: width * 0.62,
      child: CustomPaint(painter: _CloudPainter(color ?? c.gold, inner, curl ?? c.goldEdge, c)),
    );
    return flip ? Transform.flip(flipX: true, child: box) : box;
  }
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter(this.color, this.inner, this.curl, this.colors);

  final Color color;
  final Color inner;
  final Color curl;
  final PaperColors colors;

  static const _lobes = [(-0.55, 0.12, 0.32), (-0.05, -0.14, 0.42), (0.5, 0.06, 0.34)];

  static final _outer = _shape(1);
  static final _inner = _shape(0.72);

  static Path _shape(double k) {
    var p = Path()
      ..addRRect(
        k < 1
            ? RRect.fromLTRBR(-0.72, 0.12, 0.72, 0.36, const Radius.circular(0.12))
            : RRect.fromLTRBR(-0.86, 0.06, 0.86, 0.46, const Radius.circular(0.2)),
      );
    for (final (x, y, r) in _lobes) {
      p = Path.combine(PathOperation.union, p, Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r * k)));
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 2;
    canvas
      ..translate(size.width / 2, size.height * 0.56)
      ..scale(s);
    final outer = _outer;
    final px = 1 / s; // 1 pixel trong hệ toạ độ đã scale

    // Bóng tiếp xúc nhỏ.
    canvas.drawPath(
      outer.shift(Offset(1.5 * px, 2 * px)),
      Paint()
        ..color = colors.shadow.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.2 * px),
    );
    canvas.drawPath(outer, Paint()..color = color);
    // Lớp in thứ hai, nhạt hơn.
    canvas.drawPath(_inner, Paint()..color = inner);
    // Viền sáng phía trên-trái.
    canvas.save();
    canvas.clipPath(outer);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTRB(-2, -2, 2, 2))
        ..addPath(outer, Offset(1.2 * px, 1.2 * px)),
      Paint()..color = colors.lit,
    );
    canvas.restore();

    // Nét cuộn mây.
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.1 * px, 0.045)
      ..color = curl;
    for (final (x, y, r) in _lobes) {
      final c = Offset(x, y);
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.62), math.pi * 0.9, math.pi * 1.5, false, ink);
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.3), math.pi * 1.4, math.pi * 1.3, false, ink);
    }
    canvas.drawLine(const Offset(-0.62, 0.32), const Offset(0.6, 0.32), ink);

    // Mép cắt.
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = px
        ..color = colors.cutLine,
    );
  }

  @override
  bool shouldRepaint(_CloudPainter old) =>
      old.color != color || old.inner != inner || old.curl != curl || old.colors != colors;
}

/// Dải hồi văn (回纹) kẻ mực, dùng làm viền thanh tiêu đề, thanh điều hướng.
class FretBand extends StatelessWidget {
  const FretBand({super.key, this.height = 9, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _FretPainter(color ?? context.paper.inkFaint)),
  );
}

class _FretPainter extends CustomPainter {
  const _FretPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 2;
    final w = h * 1.25;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.miter
      ..color = color;
    final path = Path();
    final top = 1.0, bottom = 1 + h;
    final n = (size.width / w).ceil();
    final offset = (size.width - n * w) / 2;
    for (var i = 0; i < n; i++) {
      final x = offset + i * w;
      // Một móc hồi văn: lên, sang phải, xuống, vào trong, lên một nửa.
      path
        ..moveTo(x, bottom)
        ..lineTo(x, top)
        ..lineTo(x + 0.8 * h, top)
        ..lineTo(x + 0.8 * h, top + 0.72 * h)
        ..lineTo(x + 0.3 * h, top + 0.72 * h)
        ..lineTo(x + 0.3 * h, top + 0.36 * h)
        ..lineTo(x + 0.52 * h, top + 0.36 * h);
    }
    path
      ..moveTo(0, bottom)
      ..lineTo(size.width, bottom);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FretPainter old) => old.color != color;
}

/// Triện son kiểu bạch văn: chữ kem trên khối son, mép hơi sứt, mực ăn không đều.
class SealStamp extends StatelessWidget {
  const SealStamp(this.text, {super.key, this.size = 30, this.color, this.angle = -0.06});

  final String text;
  final double size;
  final Color? color;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _SealPainter(text, color ?? context.paper.cinnabar, context.paper)),
    ),
  );
}

class _SealPainter extends CustomPainter {
  const _SealPainter(this.text, this.color, this.colors);

  final String text;
  final Color color;
  final PaperColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final seed = text.codeUnits.fold(17, (a, b) => a * 31 + b) & 0xffff;
    final path = PaperCut.path(size, seed: seed, radius: 2.5, wobble: 0.7);
    canvas.drawPath(path, Paint()..color = color);
    // Chỗ mực không ăn.
    final r = math.Random(seed);
    final hole = Paint()..color = colors.page.withValues(alpha: 0.28);
    canvas.save();
    canvas.clipPath(path);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        0.3 + r.nextDouble() * size.width * 0.03,
        hole,
      );
    }
    canvas.restore();
    // Khung trong.
    canvas.drawRect(
      (Offset.zero & size).deflate(size.width * 0.09),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, size.width * 0.045)
        ..color = colors.core.withValues(alpha: 0.85),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: colors.core.withValues(alpha: 0.92),
          fontSize: size.width * (text.length > 1 ? 0.36 : 0.6),
          fontWeight: FontWeight.w700,
          fontFamily: Paper.serif,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
    )..layout(maxWidth: size.width * 0.8);
    tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.text != text || old.color != color || old.colors != colors;
}

/// Đường kẻ mực tay: hơi run, đầu nét không đều.
class InkRule extends StatelessWidget {
  const InkRule({super.key, this.indent = 0, this.color, this.seed = 3});

  final double indent;
  final Color? color;
  final int seed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: indent, vertical: 6),
    child: SizedBox(
      height: 3,
      width: double.infinity,
      child: CustomPaint(painter: _InkRulePainter(color ?? context.paper.inkFaint, seed)),
    ),
  );
}

class _InkRulePainter extends CustomPainter {
  const _InkRulePainter(this.color, this.seed);

  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final y = size.height / 2;
    final path = Path()..moveTo(r.nextDouble() * 4, y + (r.nextDouble() - 0.5));
    const step = 40.0;
    for (var x = step; x < size.width + step; x += step) {
      final ex = math.min(x, size.width - r.nextDouble() * 4);
      path.quadraticBezierTo(ex - step / 2, y + (r.nextDouble() - 0.5) * 1.6, ex, y + (r.nextDouble() - 0.5) * 0.8);
    }
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      path,
      p
        ..color = color.withValues(alpha: color.a * 0.15)
        ..strokeWidth = 3,
    );
    canvas.drawPath(
      path,
      p
        ..color = color
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_InkRulePainter old) => old.color != color || old.seed != seed;
}
