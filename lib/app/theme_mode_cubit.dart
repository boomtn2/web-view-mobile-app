import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'app_settings.dart';

/// Giao diện sáng / tối / theo máy người dùng chọn. Lưu trong [AppSettings].
class ThemeModeCubit extends Cubit<ThemeMode> {
  ThemeModeCubit(super.initial);

  static const _key = 'themeMode';

  /// Chế độ đã lưu; mặc định theo máy.
  static Future<ThemeMode> load() async {
    final name = await AppSettings.read(_key);
    return ThemeMode.values.where((m) => m.name == name).firstOrNull ?? ThemeMode.system;
  }

  void select(ThemeMode mode) {
    emit(mode);
    unawaited(AppSettings.write(_key, mode == ThemeMode.system ? null : mode.name));
  }
}

/// Biểu tượng cho chế độ đang chọn.
IconData themeModeIcon(ThemeMode mode) => switch (mode) {
  ThemeMode.system => Icons.brightness_auto_outlined,
  ThemeMode.light => Icons.light_mode_outlined,
  ThemeMode.dark => Icons.dark_mode_outlined,
};

/// Hộp chọn giao diện sáng / tối.
Future<void> showThemeModePicker(BuildContext context) async {
  final cubit = context.read<ThemeModeCubit>();
  final l = context.l10n;
  final picked = await showDialog<ThemeMode>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.themeMode),
      children: [
        for (final (mode, name) in [
          (ThemeMode.system, l.themeSystem),
          (ThemeMode.light, l.themeLight),
          (ThemeMode.dark, l.themeDark),
        ])
          ListTile(
            leading: Icon(cubit.state == mode ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            title: Text(name),
            trailing: Icon(themeModeIcon(mode)),
            onTap: () => Navigator.pop(c, mode),
          ),
      ],
    ),
  );
  if (picked != null) cubit.select(picked);
}
