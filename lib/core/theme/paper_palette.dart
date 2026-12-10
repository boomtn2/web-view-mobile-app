import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bảng màu "cắt giấy Trung Hoa": giấy gạo kem, mực nâu, son chu sa, vàng kim.
///
/// Luật: không dùng trắng/đen thuần — trắng là [core] (chỉ cho viền sáng nhỏ
/// và chữ trên nền đậm), đen là [ink]; bóng đổ nhuốm màu [shadow], không xám.
abstract final class Paper {
  // Mực & giấy.
  static const ink = Color(0xFF3E2418);
  static const inkSoft = Color(0xCC3E2418); // ~0.8: chữ thân bài
  static const inkFaint = Color(0x8C3E2418); // ~0.55: nét kẻ, hoa văn
  static const page = Color(0xFFEFE2C6);
  static const pageLight = Color(0xFFF4EAD6); // thẻ nằm trên trang
  static const pageDeep = Color(0xFFE4D2AE); // ô chìm, vùng phụ
  static const core = Color(0xFFFBF5E8); // viền sáng, chữ trên nền son
  static const edge = Color(0xFFCDB487); // độ dày của tờ giấy kem
  static const cut = Color(0xFF4A2618); // nét mép cắt
  static const shadow = Color(0xFF4A2418); // sắc của bóng đổ
  static const surround = Color(0xFF2A1712); // sơn mài sau trang

  // Màu in.
  static const cinnabar = Color(0xFFB8402C); // son chu sa
  static const cinnabarDeep = Color(0xFF9C3122); // son sau chữ (6.7:1 với core)
  static const cinnabarEdge = Color(0xFF6E2116);
  static const gold = Color(0xFFD9A441);
  static const goldEdge = Color(0xFF9E7426);
  static const jade = Color(0xFF5E8C7A); // nốt mát duy nhất
  static const jadeEdge = Color(0xFF3F6455);
  static const plum = Color(0xFF7E3445);

  static const serif = 'serif';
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
