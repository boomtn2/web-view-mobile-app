import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/locale_cubit.dart';
import 'core/storage/cache_maintenance.dart';
import 'core/webview/webview_engine.dart';
import 'features/ebook/data/local_book_source.dart';
import 'features/library/data/chapter_repository_impl.dart';
import 'features/library/data/library_repository_impl.dart';
import 'features/reader/data/reader_settings_repository_impl.dart';
import 'features/reader/domain/reader_settings.dart';
import 'features/source/data/local_demo_source.dart';
import 'features/source/data/plugin_repository_impl.dart';
import 'features/translate/data/chatgpt_translator.dart';
import 'features/translate/data/codex_host_translator.dart';
import 'features/tts/data/listen_store.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();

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
  final (_, _, settings, _, _, locale, _) = await (
    _guard('plugins', plugins.init(), null),
    _guard('library', library.init(), null),
    _guard('reader settings', settingsRepository.load(), const ReaderSettings()),
    _guard('codex host', CodexHostTranslator.instance.load(), null),
    _guard('listen', listen.init(), null),
    _guard('locale', LocaleCubit.load(), null),
    _guard('ebooks', LocalBookSource.instance.init(), null),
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
        settings: settings,
        listen: listen,
        locale: locale,
      ),
    ),
  );

  // Sau khi giao diện đã hiện: dọn cache quá hạn (1 ngày) ở chế độ nền.
  unawaited(CacheMaintenance.run());
}

/// Chờ [future]; lỗi thì ghi log và trả [fallback].
Future<T> _guard<T>(String name, Future<T> future, T fallback) async {
  try {
    return await future;
  } catch (e, st) {
    debugPrint('Khởi động "$name" lỗi: $e\n$st');
    return fallback;
  }
}

/// Lỗi không ai bắt (trong widget, trong Future/Stream, từ plugin) chỉ ghi log,
/// không làm sập app; widget lỗi hiện ô báo nhỏ thay vì màn hình xám/đỏ.
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (!kDebugMode) debugPrint('Lỗi giao diện: ${details.exceptionAsString()}\n${details.stack}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Lỗi không được xử lý: $error\n$stack');
    return true; // đã xử lý: không tắt app
  };
  if (!kDebugMode) {
    ErrorWidget.builder = (details) => const _BrokenWidget();
  }
}

class _BrokenWidget extends StatelessWidget {
  const _BrokenWidget();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(8),
      child: Icon(Icons.error_outline, color: Color(0x99B3261E), size: 20, textDirection: TextDirection.ltr),
    ),
  );
}
