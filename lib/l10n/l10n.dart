import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
  /// Chuỗi theo ngôn ngữ đang dùng; widget tự dựng lại khi đổi ngôn ngữ.
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Chuỗi theo ngôn ngữ hiện tại, cho code không có `BuildContext`
/// (cubit, exception, dịch vụ nền). Cập nhật trong `App` mỗi khi đổi ngôn ngữ.
AppLocalizations get tr => L10n.current;

class L10n {
  L10n._();

  static AppLocalizations current = lookupAppLocalizations(const Locale('vi'));

  /// Ngôn ngữ app sẽ dùng: [chosen] nếu có, nếu không thì theo máy.
  static Locale resolve(Locale? chosen) {
    if (chosen != null) return chosen;
    final system = WidgetsBinding.instance.platformDispatcher.locale;
    return AppLocalizations.supportedLocales.firstWhere(
      (l) => l.languageCode == system.languageCode,
      orElse: () => const Locale('en'),
    );
  }
}
