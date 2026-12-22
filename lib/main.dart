import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'app/locale_cubit.dart';
import 'app/theme_mode_cubit.dart';
import 'core/ads/ad_config.dart';
import 'core/webview/webview_engine.dart';
import 'features/ebook/data/local_book_source.dart';
import 'features/library/data/chapter_repository_impl.dart';
import 'features/library/data/library_repository_impl.dart';
import 'features/reader/data/reader_settings_repository_impl.dart';
import 'features/source/data/local_demo_source.dart';
import 'features/source/data/plugin_repository_impl.dart';
import 'features/translate/data/chatgpt_translator.dart';
import 'features/translate/data/codex_host_translator.dart';
import 'features/tts/data/listen_store.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  if (AdConfig.supported) {
    await guardInit<void>('quảng cáo', MobileAds.instance.initialize(), null);
  }

  // Nguồn "Ebook trên máy" (file người dùng nhập); bản debug có thêm nguồn
  // "Truyện mẫu (offline)" để test không cần mạng.
  final plugins = PluginRepositoryImpl(
    WebViewEngine.instance,
    extraSources: [LocalBookSource.instance, if (kDebugMode) const LocalDemoSource()],
  );
  final library = LibraryRepositoryImpl();
  final settingsRepository = ReaderSettingsRepositoryImpl();
  final listen = ListenStore();
  // Một phần khởi động lỗi (file hỏng, hết chỗ…) không được chặn cả app:
  // phần đó dùng giá trị mặc định, app vẫn mở.
  final (_, locale, themeMode) = await (
    guardInit('library', library.init(), null),
    guardInit('locale', LocaleCubit.load(), null),
    guardInit('theme mode', ThemeModeCubit.load(), ThemeMode.system),
  ).wait;
  // Chuỗi cho phần chạy trước khi giao diện dựng xong (vd. kênh thông báo).
  L10n.current = lookupAppLocalizations(L10n.resolve(locale));

  runApp(
    App(
      deps: AppDependencies(
        engine: WebViewEngine.instance,
        translator: ChatGptTranslator.instance,
        codexHost: CodexHostTranslator.instance,
        plugins: plugins,
        library: library,
        chapters: ChapterRepositoryImpl(plugins),
        settingsRepository: settingsRepository,
        listen: listen,
        locale: locale,
        themeMode: themeMode,
      ),
    ),
  );
}
