// Đặt cwebp trong PATH hoặc khai báo CWEBP rồi chạy flutter test tool/render_paper.dart.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/theme/paper_palette.dart';
import 'package:webview/core/widgets/paper/paper_surface.dart';

void main() {
  test('Xuất các lớp giấy WebP', () async {
    final encoder = Platform.environment['CWEBP'] ?? 'cwebp';
    final temp = await Directory.systemTemp.createTemp('paper-render');
    addTearDown(() => temp.delete(recursive: true));
    final dir = await Directory('assets/paper').create(recursive: true);
    for (final colors in [PaperColors.light, PaperColors.dark]) {
      final prefix = colors.isDark ? 'dark' : 'light';
      Future<void> render(String name, Size size, CustomPainter painter, {int pad = 0, double scale = 2}) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..scale(scale)
          ..translate(pad.toDouble(), pad.toDouble());
        painter.paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          ((size.width + 2 * pad) * scale).round(),
          ((size.height + 2 * pad) * scale).round(),
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final png = await File('${temp.path}/paper.png').writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
        picture.dispose();
        final output = '${dir.path}/${prefix}_$name.webp';
        final result = await Process.run(encoder, [
          '-quiet',
          if (name == 'page') ...['-q', '85'] else ...['-lossless', '-m', '6'],
          png.path,
          '-o',
          output,
        ]);
        expect(result.exitCode, 0, reason: '$output: ${result.stderr}');
      }

      await render('page', const Size(360, 640), _PageBackgroundPainter(colors.page, colors), scale: 1);
      await render(
        'cloud',
        const Size(100, 62),
        _CloudPainter(colors.gold, const Color(0xFFE9C27A), colors.goldEdge, colors),
      );
      await render('seal', const Size(30, 30), _SealPainter(colors.cinnabar, colors), scale: 3);
      await render('seal_jade', const Size(30, 30), _SealPainter(colors.jade, colors), scale: 3);
      await render('rule', const Size(320, 3), _InkRulePainter(colors.inkFaint, 3));
      await render('fret', const Size(140, 9), _FretPainter(colors.inkFaint));
      await render(
        'nav',
        const Size(58, 34),
        PaperSurfacePainter(style: PaperStyle.cinnabar, colors: colors, shadows: false, radius: 5, seed: 21),
        pad: 1,
      );
      for (final style in PaperStyle.values) {
        for (final variant in [0, 1]) {
          final frame = style == PaperStyle.frame;
          await render(
            '${style.name}_$variant',
            const Size(112, 72),
            PaperSurfacePainter(
              style: style,
              colors: colors,
              seed: variant == 0 ? 13 : 31,
              shadows: true,
              radius: frame ? 3 : 4,
              lift: 0.8,
              wobble: frame ? 0.3 : 0.5,
            ),
            pad: 20,
          );
        }
      }
    }
  });
}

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
    if (style == PaperStyle.frame) {
      // Gộp bóng và viền bìa, để vùng ảnh ở giữa trong suốt.
      canvas.drawPath(path, Paint()..blendMode = BlendMode.clear);
    }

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

class _SealPainter extends CustomPainter {
  const _SealPainter(this.color, this.colors);

  final Color color;
  final PaperColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const seed = 43;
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
  }

  @override
  bool shouldRepaint(_SealPainter old) => false;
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
