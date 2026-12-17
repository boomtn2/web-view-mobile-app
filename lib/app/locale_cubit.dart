import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'app_settings.dart';

/// Ngôn ngữ giao diện người dùng chọn; null = theo ngôn ngữ của máy.
/// Lưu trong [AppSettings].
class LocaleCubit extends Cubit<Locale?> {
  LocaleCubit(super.initial);

  static const _key = 'locale';

  /// Đọc ngôn ngữ đã lưu (null nếu chưa chọn hoặc không còn hỗ trợ).
  static Future<Locale?> load() async {
    final code = await AppSettings.read(_key);
    if (code is! String) return null;
    return AppLocalizations.supportedLocales.where((l) => l.languageCode == code).firstOrNull;
  }

  void select(Locale? locale) {
    emit(locale);
    unawaited(AppSettings.write(_key, locale?.languageCode));
  }
}

/// Tên ngôn ngữ viết bằng chính ngôn ngữ đó.
const languageNames = {'vi': 'Tiếng Việt', 'en': 'English'};

/// Hộp chọn ngôn ngữ giao diện.
Future<void> showLanguagePicker(BuildContext context) async {
  final cubit = context.read<LocaleCubit>();
  final current = cubit.state?.languageCode;
  final l = context.l10n;
  // '' = theo hệ thống (null không phân biệt được với "bấm ra ngoài").
  final picked = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.language),
      children: [
        for (final (code, name) in [('', l.languageSystem), for (final e in languageNames.entries) (e.key, e.value)])
          ListTile(
            leading: Icon((current ?? '') == code ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            title: Text(name),
            onTap: () => Navigator.pop(c, code),
          ),
      ],
    ),
  );
  if (picked != null) cubit.select(picked.isEmpty ? null : Locale(picked));
}
