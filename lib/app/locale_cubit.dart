import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/storage/app_storage.dart';
import '../l10n/l10n.dart';

/// Ngôn ngữ giao diện người dùng chọn; null = theo ngôn ngữ của máy.
/// Lưu ở `<thư mục app>/app_settings.json`.
class LocaleCubit extends Cubit<Locale?> {
  LocaleCubit(super.initial);

  static Future<File> _file() async => File(AppStorage.join((await AppStorage.root()).path, 'app_settings.json'));

  /// Đọc ngôn ngữ đã lưu (null nếu chưa chọn hoặc không còn hỗ trợ).
  static Future<Locale?> load() async {
    final j = await AppStorage.readJson(await _file());
    final code = j is Map ? j['locale'] : null;
    if (code is! String) return null;
    return AppLocalizations.supportedLocales.where((l) => l.languageCode == code).firstOrNull;
  }

  void select(Locale? locale) {
    emit(locale);
    unawaited(_save(locale));
  }

  static Future<void> _save(Locale? locale) async {
    final f = await _file();
    final j = await AppStorage.readJson(f);
    final map = j is Map ? Map<String, dynamic>.from(j) : <String, dynamic>{};
    if (locale == null) {
      map.remove('locale');
    } else {
      map['locale'] = locale.languageCode;
    }
    await AppStorage.writeJson(f, map);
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
