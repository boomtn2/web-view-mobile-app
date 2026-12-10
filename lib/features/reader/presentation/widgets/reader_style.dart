import 'package:material_ui/material_ui.dart';

import '../../domain/reader_settings.dart';

extension ReaderModeIcon on ReaderMode {
  IconData get icon => switch (this) {
    ReaderMode.scroll => Icons.swap_vert,
    ReaderMode.slide => Icons.swap_horiz,
    ReaderMode.flip => Icons.auto_stories,
  };
}

/// Chuyển cài đặt thành kiểu chữ để vẽ.
extension ReaderSettingsStyle on ReaderSettings {
  TextStyle bodyStyle() =>
      TextStyle(fontSize: fontSize, height: lineHeight, color: theme.text, fontFamily: font.family);

  TextStyle titleStyle() => TextStyle(
    fontSize: fontSize * 1.3,
    height: 1.4,
    fontWeight: FontWeight.bold,
    color: theme.text,
    fontFamily: font.family,
  );

  TextAlign get textAlign => justify ? TextAlign.justify : TextAlign.start;
}
