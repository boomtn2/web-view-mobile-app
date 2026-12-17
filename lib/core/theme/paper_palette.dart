import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Hằng số không đổi theo chế độ sáng/tối. Màu nằm ở [PaperColors].
abstract final class Paper {
  static const serif = 'serif';
}

/// Bảng màu "cắt giấy Trung Hoa": giấy gạo kem, mực nâu, son chu sa, vàng kim.
/// Bản tối là "giấy sơn mài đêm": nền nâu than, chữ kem, son sáng hơn một chút.
///
/// Lấy theo chế độ hiện tại bằng `context.paper`. Luật: không dùng trắng/đen
/// thuần — chữ là [ink], chữ trên nền son là [core]; bóng đổ nhuốm màu [shadow].
@immutable
class PaperColors extends ThemeExtension<PaperColors> {
  const PaperColors({
    required this.brightness,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.inkMuted,
    required this.page,
    required this.pageLight,
    required this.pageDeep,
    required this.pageHigh,
    required this.core,
    required this.edge,
    required this.cut,
    required this.shadow,
    required this.surround,
    required this.track,
    required this.outline,
    required this.lit,
    required this.grain,
    required this.cinnabar,
    required this.cinnabarDeep,
    required this.cinnabarEdge,
    required this.cinnabarSoft,
    required this.gold,
    required this.goldEdge,
    required this.goldSoft,
    required this.onGold,
    required this.jade,
    required this.jadeEdge,
    required this.error,
  });

  static const light = PaperColors(
    brightness: Brightness.light,
    ink: Color(0xFF3E2418),
    inkSoft: Color(0xCC3E2418), // ~0.8: chữ thân bài
    inkFaint: Color(0x8C3E2418), // ~0.55: nét kẻ, hoa văn
    inkMuted: Color(0xFF6A4A36), // chữ phụ
    page: Color(0xFFEFE2C6),
    pageLight: Color(0xFFF4EAD6), // thẻ nằm trên trang
    pageDeep: Color(0xFFE4D2AE), // ô chìm, vùng phụ
    pageHigh: Color(0xFFEADBBB),
    core: Color(0xFFFBF5E8), // chữ trên nền son
    edge: Color(0xFFCDB487), // độ dày của tờ giấy
    cut: Color(0xFF4A2618), // nét mép cắt
    shadow: Color(0xFF4A2418), // sắc của bóng đổ
    surround: Color(0xFF2A1712), // sơn mài sau trang
    track: Color(0xFFD9C49C),
    outline: Color(0xFF9C7F62),
    lit: Color(0xB3FBF5E8), // viền sáng mép trên-trái
    grain: 1,
    cinnabar: Color(0xFFB8402C), // son chu sa
    cinnabarDeep: Color(0xFF9C3122), // son sau chữ (6.7:1 với core)
    cinnabarEdge: Color(0xFF6E2116),
    cinnabarSoft: Color(0xFFF0CDBF),
    gold: Color(0xFFD9A441),
    goldEdge: Color(0xFF9E7426),
    goldSoft: Color(0xFFF1DDAE),
    onGold: Color(0xFF3E2418),
    jade: Color(0xFF5E8C7A), // nốt mát duy nhất
    jadeEdge: Color(0xFF3F6455),
    error: Color(0xFF8E2A1E),
  );

  static const dark = PaperColors(
    brightness: Brightness.dark,
    ink: Color(0xFFEADCC2),
    inkSoft: Color(0xD1EADCC2),
    inkFaint: Color(0x80EADCC2),
    inkMuted: Color(0xFFB9A588),
    page: Color(0xFF221813),
    pageLight: Color(0xFF2E221B),
    pageDeep: Color(0xFF1A120E),
    pageHigh: Color(0xFF382A21),
    core: Color(0xFFFBF5E8),
    edge: Color(0xFF130C09),
    cut: Color(0xFF5A4334), // mép cắt bắt sáng trên nền tối
    shadow: Color(0xFF050302),
    surround: Color(0xFF0D0806),
    track: Color(0xFF4A3A2E),
    outline: Color(0xFF8A7360),
    lit: Color(0x1FFFF0D8),
    grain: 0.35,
    cinnabar: Color(0xFFD5654D),
    cinnabarDeep: Color(0xFFB4462F),
    cinnabarEdge: Color(0xFF5A1A10),
    cinnabarSoft: Color(0xFF5A2A20),
    gold: Color(0xFFD9A441),
    goldEdge: Color(0xFF8A6420),
    goldSoft: Color(0xFF4A3A1E),
    onGold: Color(0xFF3E2418),
    jade: Color(0xFF6E9E8B),
    jadeEdge: Color(0xFF4F7D6B),
    error: Color(0xFFE07A66),
  );

  final Brightness brightness;

  // Mực & giấy.
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color inkMuted;
  final Color page;
  final Color pageLight;
  final Color pageDeep;
  final Color pageHigh;
  final Color core;
  final Color edge;
  final Color cut;
  final Color shadow;
  final Color surround;
  final Color track;
  final Color outline;

  /// Viền sáng mép trên-trái của tờ giấy.
  final Color lit;

  /// Độ đậm của thớ giấy (0..1).
  final double grain;

  // Màu in.
  final Color cinnabar;
  final Color cinnabarDeep;
  final Color cinnabarEdge;
  final Color cinnabarSoft;
  final Color gold;
  final Color goldEdge;
  final Color goldSoft;
  final Color onGold;
  final Color jade;
  final Color jadeEdge;
  final Color error;

  bool get isDark => brightness == Brightness.dark;

  /// Nét mép cắt dùng cho viền widget Material.
  Color get cutLine => cut.withValues(alpha: 0.85);

  @override
  PaperColors copyWith() => this;

  // Đổi chế độ: chuyển hẳn ở giữa (ThemeData tự làm mờ chuyển các màu Material).
  @override
  PaperColors lerp(PaperColors? other, double t) => other == null || t < 0.5 ? this : other;
}

extension PaperColorsOf on BuildContext {
  /// Bảng màu giấy theo chế độ sáng/tối hiện tại.
  PaperColors get paper => Theme.of(this).extension<PaperColors>() ?? PaperColors.light;
}

/// Lò xo bản lề: vượt đà ~10% rồi rung 2–3 nhịp, lặng trước khi hết.
/// Dùng cho thứ "bật dựng lên"; khi gập lại dùng [Curves.easeInCubic].
class PaperSpring extends Curve {
  const PaperSpring();

  @override
  double transformInternal(double t) => 1 - math.exp(-7 * t) * math.cos(3 * math.pi * t);
}

/// Đường cong "cánh giấy" dùng chung.
const paperSpring = PaperSpring();
