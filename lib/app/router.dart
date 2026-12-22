import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ads/ad_banner.dart';
import '../core/network/network_status.dart';
import '../core/storage/cache_maintenance.dart';
import '../core/widgets/empty_view.dart';
import '../core/widgets/paper/paper.dart';
import '../features/book_detail/presentation/book_detail_cubit.dart';
import '../features/book_detail/presentation/book_detail_page.dart';
import '../features/browser/presentation/browser_page.dart';
import '../features/comic/data/comic_translator.dart';
import '../features/comic/presentation/comic_translate_cubit.dart';
import '../features/ebook/data/local_book_source.dart';
import '../features/explore/presentation/book_list_view.dart';
import '../features/explore/presentation/explore_page.dart';
import '../features/explore/presentation/filter_search_page.dart';
import '../features/explore/presentation/search_cubit.dart';
import '../features/explore/presentation/search_page.dart';
import '../features/library/domain/chapter_repository.dart';
import '../features/library/domain/library_repository.dart';
import '../features/library/presentation/downloads_page.dart';
import '../features/library/presentation/history_page.dart';
import '../features/library/presentation/shelf_page.dart';
import '../features/reader/presentation/reader_cubit.dart';
import '../features/reader/presentation/reader_page.dart';
import '../features/reader/presentation/reader_settings_cubit.dart';
import '../features/source/domain/book.dart';
import '../features/source/domain/novel_source.dart';
import '../features/source/domain/plugin_repository.dart';
import '../features/source/presentation/plugins_cubit.dart';
import '../features/source/presentation/plugins_page.dart';
import '../features/translate/data/chatgpt_translator.dart';
import '../features/translate/data/codex_host_translator.dart';
import '../features/translate/data/mirai_translator.dart';
import '../features/translate/data/translator.dart';
import '../features/translate/presentation/translate_cubit.dart';
import '../l10n/l10n.dart';
import 'home_shell.dart';
import 'routes.dart';
import 'settings_page.dart';

// Tủ sách chỉ cần thư viện. Đợi đúng dữ liệu của màn hình sắp mở, kể cả khi
// mở bằng đường dẫn trực tiếp hoặc chạm ngay sau khung hình đầu tiên.
Future<void> prepareRoute(BuildContext context, Uri uri) async {
  final path = uri.path;
  final url = uri.queryParameters['url'] ?? '';
  final reader = path == '/read';
  final book = path == '/book';
  final settings = path == Routes.settings;
  final history = path == Routes.history;
  final browser = path == '/browser';
  final needsSettings = reader || settings || browser || path == Routes.plugins;
  final prefs = needsSettings ? context.read<ReaderSettingsCubit>() : null;
  await Future.wait([
    if (prefs != null) prefs.ensureLoaded(),
    if (!history && path != Routes.downloads) context.read<PluginsCubit>().ensureLoaded(),
    if ((reader || book) && LocalBookSource.isLocal(url)) LocalBookSource.instance.loadBook(url),
    if (browser) CacheMaintenance.webView(),
  ]);
  // Khóa bản dịch cũ có chứa tên mô hình Mirai.
  if (reader && prefs?.state.translateEngine == TranslateEngine.mirai) await MiraiTranslator.load();
}

GoRouter createRouter({Future<void> Function(BuildContext, Uri)? prepare}) => GoRouter(
  initialLocation: Routes.shelf,
  redirect: (context, state) {
    if (prepare == null || state.uri.path == Routes.shelf || state.uri.path == Routes.history) return null;
    return prepare(context, state.uri).then<String?>((_) => null);
  },
  routes: [
    // Bốn tab có thanh điều hướng; mỗi tab giữ ngăn xếp màn hình riêng.
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => HomeShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.shelf,
              pageBuilder: (_, state) => NoTransitionPage(key: state.pageKey, child: const ShelfPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.history,
              pageBuilder: (_, state) => NoTransitionPage(key: state.pageKey, child: const HistoryPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.explore,
              pageBuilder: (_, state) => NoTransitionPage(key: state.pageKey, child: const ExplorePage()),
              routes: [
                GoRoute(
                  path: 'list',
                  builder: (context, state) {
                    final q = state.uri.queryParameters;
                    return _withSource(
                      context,
                      q['source'],
                      (source) => Scaffold(
                        appBar: PaperAppBar(title: Text(q['title'] ?? '')),
                        body: BookListView(source: source, url: q['url']!),
                        bottomNavigationBar: const AdBanner(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.settings,
              pageBuilder: (_, state) => NoTransitionPage(key: state.pageKey, child: const SettingsPage()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(path: Routes.downloads, builder: (_, _) => const DownloadsPage()),

    // Các màn hình dưới đây phủ lên cả thanh điều hướng.
    GoRoute(
      path: '/book',
      builder: (context, state) {
        final q = state.uri.queryParameters;
        final url = q['url']!;
        return BlocProvider(
          create: (context) => BookDetailCubit(
            url,
            context.read<PluginRepository>().sourceForUrl(url),
            context.read<LibraryRepository>(),
            context.read<NetworkCubit>(),
          ),
          child: BookDetailPage(
            title: q['title'] ?? '',
            preview: switch (state.extra) {
              final Map<String, dynamic> data when data['url'] == url => BookSummary.fromJson(data),
              _ => null,
            },
          ),
        );
      },
    ),
    GoRoute(
      path: '/read',
      builder: (context, state) {
        final q = state.uri.queryParameters;
        final preferences = context.read<ReaderSettingsCubit>();
        String translationId() => preferences.state.translateEngine == TranslateEngine.mirai
            ? 'mirai-${MiraiTranslator.current.model}'
            : preferences.state.translateEngine.name;
        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (context) => ReaderCubit(
                translationId: translationId,
                chapterUrl: q['url']!,
                bookUrl: q['book'],
                bookTitle: q['title'],
                chapters: context.read<ChapterRepository>(),
                library: context.read<LibraryRepository>(),
                plugins: context.read<PluginRepository>(),
                network: context.read<NetworkCubit>(),
              )..load(progress: double.tryParse(q['p'] ?? '') ?? 0),
            ),
            BlocProvider(
              create: (context) {
                final settings = context.read<ReaderSettingsCubit>();
                final gpt = context.read<ChatGptTranslator>();
                final codex = context.read<CodexHostTranslator>();
                return TranslateCubit(
                  () => switch (settings.state.translateEngine) {
                    TranslateEngine.codex => codex,
                    TranslateEngine.mirai => MiraiTranslator.current,
                    TranslateEngine.chatgpt => gpt,
                  },
                  cacheId: translationId,
                  enabled: settings.state.translate,
                  network: context.read<NetworkCubit>(),
                );
              },
            ),
            BlocProvider(
              create: (context) {
                final settings = context.read<ReaderSettingsCubit>();
                return ComicTranslateCubit(
                  ComicTranslator.instance,
                  api: () => settings.state.translateEngine.api,
                  enabled: settings.state.translate,
                  network: context.read<NetworkCubit>(),
                );
              },
            ),
          ],
          child: const ReaderPage(),
        );
      },
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => _withSource(
        context,
        state.uri.queryParameters['source'],
        (source) => BlocProvider(
          create: (context) => SearchCubit(source, context.read<NetworkCubit>()),
          child: const SearchPage(),
        ),
      ),
    ),
    GoRoute(
      path: '/filter',
      builder: (context, state) =>
          _withSource(context, state.uri.queryParameters['source'], (source) => FilterSearchPage(source: source)),
    ),
    GoRoute(
      path: '/filter-results',
      builder: (context, state) {
        final q = state.uri.queryParameters;
        return _withSource(
          context,
          q['source'],
          (source) => Scaffold(
            appBar: PaperAppBar(title: Text(q['title'] ?? '')),
            body: BookListView(source: source, url: q['url']!),
            bottomNavigationBar: const AdBanner(),
          ),
        );
      },
    ),
    GoRoute(path: Routes.plugins, builder: (_, _) => const PluginsPage()),
    GoRoute(
      path: '/browser',
      builder: (context, state) {
        final q = state.uri.queryParameters;
        return BrowserPage(url: q['url']!, title: q['title'] ?? '', hint: q['hint']);
      },
    ),
  ],
);

/// Dựng màn hình cần nguồn [id]; nguồn đã bị gỡ thì báo.
Widget _withSource(BuildContext context, String? id, Widget Function(NovelSource source) builder) {
  final source = id == null ? null : context.read<PluginsCubit>().state.sourceById(id);
  if (source != null) return builder(source);
  return Scaffold(
    appBar: const PaperAppBar(title: Text('')),
    body: EmptyView(icon: Icons.extension_off_outlined, text: context.l10n.sourceNotInstalled),
  );
}
