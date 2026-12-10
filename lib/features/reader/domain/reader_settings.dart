import 'dart:ui' show Color;

import '../../translate/data/translator.dart';

export '../../translate/data/translator.dart' show TranslateEngine;

/// Cách chuyển trang khi đọc.
enum ReaderMode {
  scroll('Cuộn dọc'),
  slide('Trượt ngang'),
  flip('Lật trang');

  const ReaderMode(this.label);
  final String label;
}

/// Màu nền và chữ.
class ReaderTheme {
  const ReaderTheme(this.id, this.name, this.background, this.text, {this.dark = false});

  final String id;
  final String name;
  final Color background;
  final Color text;
  final bool dark;

  Color get secondaryText => text.withValues(alpha: 0.6);

  static const all = [
    ReaderTheme('light', 'Sáng', Color(0xFFFFFFFF), Color(0xFF222222)),
    ReaderTheme('paper', 'Giấy', Color(0xFFF4ECD8), Color(0xFF3B2F22)),
    ReaderTheme('green', 'Xanh dịu', Color(0xFFCFE6D0), Color(0xFF1E3322)),
    ReaderTheme('gray', 'Xám', Color(0xFFE3E3E3), Color(0xFF2A2A2A)),
    ReaderTheme('dark', 'Tối', Color(0xFF1E1F22), Color(0xFFCBCBCB), dark: true),
    ReaderTheme('black', 'Đen', Color(0xFF000000), Color(0xFF9E9E9E), dark: true),
  ];

  static ReaderTheme byId(String? id) => all.firstWhere((t) => t.id == id, orElse: () => all[1]);
}

/// Phông chữ có sẵn trên máy (không đóng gói thêm phông).
class ReaderFont {
  const ReaderFont(this.id, this.name, this.family);

  final String id;
  final String name;
  final String? family;

  static const all = [
    ReaderFont('default', 'Mặc định', null),
    ReaderFont('serif', 'Có chân', 'serif'),
    ReaderFont('mono', 'Đơn cách', 'monospace'),
  ];

  static ReaderFont byId(String? id) => all.firstWhere((f) => f.id == id, orElse: () => all.first);
}

/// Cài đặt trình đọc.
class ReaderSettings {
  const ReaderSettings({
    this.mode = ReaderMode.slide,
    this.theme = const ReaderTheme('paper', 'Giấy', Color(0xFFF4ECD8), Color(0xFF3B2F22)),
    this.font = const ReaderFont('default', 'Mặc định', null),
    this.fontSize = 19,
    this.lineHeight = 1.7,
    this.paragraphSpacing = 10,
    this.horizontalPadding = 20,
    this.justify = true,
    this.indent = false,
    this.dim = 0,
    this.tapToTurn = true,
    this.fullscreen = true,
    this.translate = false,
    this.translateEngine = TranslateEngine.codex,
  });

  factory ReaderSettings.fromJson(Map<String, dynamic> j) {
    const d = ReaderSettings();
    double n(String k, double fallback, double min, double max) =>
        ((j[k] as num?)?.toDouble() ?? fallback).clamp(min, max);
    bool b(String k, bool fallback) => j[k] is bool ? j[k] as bool : fallback;
    return ReaderSettings(
      mode: ReaderMode.values.asNameMap()[j['mode']] ?? d.mode,
      theme: ReaderTheme.byId(j['theme'] as String?),
      font: ReaderFont.byId(j['font'] as String?),
      fontSize: n('fontSize', d.fontSize, 12, 40),
      lineHeight: n('lineHeight', d.lineHeight, 1.1, 2.6),
      paragraphSpacing: n('paragraphSpacing', d.paragraphSpacing, 0, 32),
      horizontalPadding: n('horizontalPadding', d.horizontalPadding, 4, 48),
      dim: n('dim', d.dim, 0, 0.8),
      justify: b('justify', d.justify),
      indent: b('indent', d.indent),
      tapToTurn: b('tapToTurn', d.tapToTurn),
      fullscreen: b('fullscreen', d.fullscreen),
      translate: b('translate', d.translate),
      translateEngine: TranslateEngine.values.asNameMap()[j['translateEngine']] ?? d.translateEngine,
    );
  }

  final ReaderMode mode;
  final ReaderTheme theme;
  final ReaderFont font;
  final double fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final double horizontalPadding;
  final bool justify;

  /// Thụt đầu dòng mỗi đoạn.
  final bool indent;

  /// Làm tối màn hình thêm (0 = không), không cần quyền chỉnh độ sáng.
  final double dim;

  /// Chạm hai bên màn hình để sang trang.
  final bool tapToTurn;

  /// Ẩn thanh trạng thái hệ thống khi đọc.
  final bool fullscreen;

  /// Tự dịch khi mở chương.
  final bool translate;

  /// Máy dịch: Codex Host hoặc ChatGPT web.
  final TranslateEngine translateEngine;

  /// Đổi khi bố cục chữ đổi (thì phải chia lại trang).
  String get layoutKey => '${font.id}|$fontSize|$lineHeight|$paragraphSpacing|$horizontalPadding|$justify|$indent';

  /// Thụt đầu dòng bằng hai khoảng trắng rộng.
  String paragraphText(String p) => indent ? '  $p' : p;

  ReaderSettings copyWith({
    ReaderMode? mode,
    ReaderTheme? theme,
    ReaderFont? font,
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? horizontalPadding,
    bool? justify,
    bool? indent,
    double? dim,
    bool? tapToTurn,
    bool? fullscreen,
    bool? translate,
    TranslateEngine? translateEngine,
  }) => ReaderSettings(
    mode: mode ?? this.mode,
    theme: theme ?? this.theme,
    font: font ?? this.font,
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    horizontalPadding: horizontalPadding ?? this.horizontalPadding,
    justify: justify ?? this.justify,
    indent: indent ?? this.indent,
    dim: dim ?? this.dim,
    tapToTurn: tapToTurn ?? this.tapToTurn,
    fullscreen: fullscreen ?? this.fullscreen,
    translate: translate ?? this.translate,
    translateEngine: translateEngine ?? this.translateEngine,
  );

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'theme': theme.id,
    'font': font.id,
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'paragraphSpacing': paragraphSpacing,
    'horizontalPadding': horizontalPadding,
    'dim': dim,
    'justify': justify,
    'indent': indent,
    'tapToTurn': tapToTurn,
    'fullscreen': fullscreen,
    'translate': translate,
    'translateEngine': translateEngine.name,
  };
}

abstract class ReaderSettingsRepository {
  Future<ReaderSettings> load();
  Future<void> save(ReaderSettings settings);
}
