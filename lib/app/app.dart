import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/paper_theme.dart';
import '../core/webview/webview_engine.dart';
import '../features/explore/presentation/explore_cubit.dart';
import '../features/library/domain/chapter_repository.dart';
import '../features/library/domain/library_repository.dart';
import '../features/library/presentation/download_cubit.dart';
import '../features/library/presentation/library_cubit.dart';
import '../features/reader/domain/reader_settings.dart';
import '../features/reader/presentation/reader_settings_cubit.dart';
import '../features/source/domain/plugin_repository.dart';
import '../features/source/presentation/plugins_cubit.dart';
import '../features/translate/data/chatgpt_translator.dart';
import '../features/translate/data/codex_host_translator.dart';
import '../features/tts/data/listen_store.dart';
import '../features/tts/presentation/tts_audio_handler.dart';
import '../features/tts/presentation/tts_player.dart';
import 'router.dart';

/// Các đối tượng dùng chung, tạo một lần lúc khởi động (xem `main.dart`).
class AppDependencies {
  const AppDependencies({
    required this.engine,
    required this.translator,
    required this.codexHost,
    required this.plugins,
    required this.library,
    required this.chapters,
    required this.settingsRepository,
    required this.settings,
    required this.listen,
  });

  final WebViewEngine engine;
  final ChatGptTranslator translator;
  final CodexHostTranslator codexHost;
  final PluginRepository plugins;
  final LibraryRepository library;
  final ChapterRepository chapters;
  final ReaderSettingsRepository settingsRepository;

  /// Cài đặt trình đọc đã nạp sẵn.
  final ReaderSettings settings;

  /// Lịch sử nghe và cài đặt giọng đọc.
  final ListenStore listen;
}

class App extends StatefulWidget {
  const App({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  static TtsPlayer _createPlayer(BuildContext context, AppDependencies d) {
    final settings = context.read<ReaderSettingsCubit>();
    final player = TtsPlayer(
      chapters: d.chapters,
      store: d.listen,
      translators: () => switch (settings.state.translateEngine) {
        TranslateEngine.codex => (translator: d.codexHost, background: true),
        // ChatGPT web cần mở khung chat trên màn hình: chỉ dùng bản đã dịch sẵn.
        TranslateEngine.chatgpt => (translator: d.translator, background: false),
      },
      sourceLanguageOf: (url) => d.plugins.sourceForUrl(url).language,
    );
    TtsAudioHandler.init(player);
    return player;
  }

  late final GoRouter _router = createRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.deps;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: d.engine),
        RepositoryProvider.value(value: d.translator),
        RepositoryProvider.value(value: d.codexHost),
        RepositoryProvider.value(value: d.plugins),
        RepositoryProvider.value(value: d.library),
        RepositoryProvider.value(value: d.chapters),
        RepositoryProvider.value(value: d.listen),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => PluginsCubit(d.plugins)),
          BlocProvider(create: (_) => LibraryCubit(d.library)),
          BlocProvider(create: (_) => DownloadCubit(d.chapters, d.library)),
          BlocProvider(create: (_) => ReaderSettingsCubit(d.settingsRepository, d.settings)),
          BlocProvider(create: (_) => ExploreCubit()),
          // Nghe truyện: một trình phát cho cả app, chạy cả khi ở nền.
          BlocProvider(lazy: false, create: (context) => _createPlayer(context, d)),
        ],
        child: MaterialApp.router(title: 'Truyện', theme: buildPaperTheme(), routerConfig: _router),
      ),
    );
  }
}
