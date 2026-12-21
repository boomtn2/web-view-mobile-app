import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/network_banner.dart';
import '../core/network/network_status.dart';
import '../core/theme/paper_palette.dart';
import '../core/theme/paper_theme.dart';
import '../core/webview/webview_engine.dart';
import '../features/audiobook/presentation/audio_book_player.dart';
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
import '../features/translate/data/mirai_translator.dart';
import '../features/tts/data/listen_store.dart';
import '../features/tts/presentation/listen_audio_handler.dart';
import '../features/tts/presentation/tts_player.dart';
import '../l10n/l10n.dart';
import 'locale_cubit.dart';
import 'router.dart';
import 'theme_mode_cubit.dart';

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
    this.locale,
    this.themeMode = ThemeMode.system,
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

  /// Ngôn ngữ giao diện đã lưu; null = theo máy.
  final Locale? locale;

  /// Giao diện sáng / tối đã lưu.
  final ThemeMode themeMode;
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
        TranslateEngine.mirai => (translator: MiraiTranslator.current, background: true),
        TranslateEngine.codex => (translator: d.codexHost, background: true),
        // ChatGPT web cần mở khung chat trên màn hình: chỉ dùng bản đã dịch sẵn.
        TranslateEngine.chatgpt => (translator: d.translator, background: false),
      },
      sourceLanguageOf: (url) => d.plugins.sourceForUrl(url).languageOf(url),
    );
    // Hai trình nghe dùng chung một dịch vụ nền / thông báo.
    final audio = context.read<AudioBookPlayer>();
    ListenAudioHandler.bindExclusive(player, audio);
    WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) {
      if (!player.isClosed && !audio.isClosed) return ListenAudioHandler.init(player, audio);
    });
    return player;
  }

  static AudioBookPlayer _createAudioPlayer(AppDependencies d) => AudioBookPlayer(
    chapters: d.chapters,
    store: d.listen,
    // Mục lục để dựng lại danh sách phát khi "Nghe tiếp": bản lưu sẵn, không có thì tải.
    loadBook: (url) async => await d.library.loadDetail(url) ?? await d.plugins.sourceForUrl(url).fetchBook(url),
  );

  late final GoRouter _router = createRouter();
  final _light = buildPaperTheme();
  final _dark = buildPaperTheme(PaperColors.dark);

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
          BlocProvider(lazy: false, create: (_) => NetworkCubit()),
          BlocProvider(create: (context) => DownloadCubit(d.chapters, d.library, context.read<NetworkCubit>())),
          BlocProvider(create: (_) => ReaderSettingsCubit(d.settingsRepository, d.settings)),
          BlocProvider(create: (_) => ExploreCubit()),
          BlocProvider(create: (_) => LocaleCubit(d.locale)),
          BlocProvider(create: (_) => ThemeModeCubit(d.themeMode)),
          // Nghe truyện: một trình phát cho cả app, chạy cả khi ở nền.
          BlocProvider(lazy: false, create: (_) => _createAudioPlayer(d)),
          BlocProvider(lazy: false, create: (context) => _createPlayer(context, d)),
        ],
        child: Builder(
          builder: (context) => BlocListener<NetworkCubit, NetworkState>(
            listenWhen: (a, b) => a.connection != b.connection,
            listener: (_, s) {
              if (s.offline) d.engine.cancelNetwork();
            },
            child: MaterialApp.router(
              onGenerateTitle: (context) => context.l10n.appTitle,
              theme: _light,
              darkTheme: _dark,
              themeMode: context.watch<ThemeModeCubit>().state,
              routerConfig: _router,
              locale: L10n.resolve(context.watch<LocaleCubit>().state),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
              // Cho code không có BuildContext (cubit, exception…) dùng `tr`.
              builder: (context, child) {
                L10n.current = context.l10n;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    child ?? const SizedBox.shrink(),
                    const Positioned(top: 0, left: 0, right: 0, child: NetworkBanner()),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
