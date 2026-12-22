import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/app/locale_cubit.dart';
import 'package:webview/app/router.dart';
import 'package:webview/app/settings_page.dart';
import 'package:webview/app/theme_mode_cubit.dart';
import 'package:webview/features/audiobook/presentation/audio_book_player.dart';
import 'package:webview/features/explore/presentation/explore_cubit.dart';
import 'package:webview/features/library/domain/library_book.dart';
import 'package:webview/features/library/presentation/download_cubit.dart';
import 'package:webview/features/library/presentation/downloads_page.dart';
import 'package:webview/features/library/presentation/library_cubit.dart';
import 'package:webview/features/library/presentation/shelf_page.dart';
import 'package:webview/features/reader/domain/reader_settings.dart';
import 'package:webview/features/reader/presentation/reader_settings_cubit.dart';
import 'package:webview/features/source/presentation/plugins_cubit.dart';
import 'package:webview/features/tts/presentation/tts_player.dart';
import 'package:webview/l10n/app_localizations.dart';

class _Idle<S> extends Fake implements StateStreamable<S> {
  _Idle(this.state);
  @override
  final S state;
  @override
  Stream<S> get stream => const Stream.empty();
}

class _Audio extends _Idle<AudioBookState> implements AudioBookPlayer {
  _Audio() : super(const AudioBookState());
}

class _Speech extends _Idle<TtsState> implements TtsPlayer {
  _Speech() : super(const TtsState());
}

class _Plugins extends _Idle<PluginsState> implements PluginsCubit {
  _Plugins() : super(const PluginsState());
}

class _Library extends _Idle<LibraryState> implements LibraryCubit {
  _Library([Map<String, LibraryBook> books = const {}]) : super(LibraryState(books));
}

class _Downloads extends _Idle<DownloadState> implements DownloadCubit {
  _Downloads() : super(const DownloadState());
}

class _Prefs extends Fake implements ReaderSettingsRepository {}

void main() {
  testWidgets('Populated shelf recovers when the viewport shrinks to zero', (tester) async {
    final width = ValueNotifier(360.0);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ExploreCubit()),
          BlocProvider<LibraryCubit>.value(
            value: _Library({'b': LibraryBook(url: 'b', title: 'Alice', addedAt: DateTime(2025), inShelf: true)}),
          ),
          BlocProvider<PluginsCubit>.value(value: _Plugins()),
          BlocProvider<DownloadCubit>.value(value: _Downloads()),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Center(
            child: ValueListenableBuilder<double>(
              valueListenable: width,
              builder: (_, w, _) => SizedBox(width: w, child: const ShelfPage()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    for (final w in [0.0, 24.0, 360.0]) {
      width.value = w;
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Alice'), findsOneWidget);
  });

  for (final lang in ['vi', 'en']) {
    testWidgets('Shelf opens downloads, Settings opens language picker ($lang)', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = createRouter();
      addTearDown(router.dispose);
      final locale = Locale(lang);
      final l = lookupAppLocalizations(locale);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TtsPlayer>.value(value: _Speech()),
            BlocProvider<AudioBookPlayer>.value(value: _Audio()),
            BlocProvider<PluginsCubit>.value(value: _Plugins()),
            BlocProvider<LibraryCubit>.value(value: _Library()),
            BlocProvider<DownloadCubit>.value(value: _Downloads()),
            BlocProvider(create: (_) => ExploreCubit()),
            BlocProvider(create: (_) => LocaleCubit(locale)),
            BlocProvider(create: (_) => ThemeModeCubit(ThemeMode.system)),
            BlocProvider(create: (_) => ReaderSettingsCubit(_Prefs(), const ReaderSettings())),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ShelfPage), findsOneWidget);
      await tester.tap(find.text(l.navHistory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.tabByBook));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.text(l.navShelf));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.navHistory));
      await tester.pumpAndSettle();
      expect(find.text(l.noHistory), findsOneWidget);
      await tester.tap(find.text(l.navShelf));
      await tester.pumpAndSettle();
      expect(find.text(l.navDownloads), findsOneWidget);
      await tester.tap(find.text(l.navDownloads));
      await tester.pumpAndSettle();
      expect(find.byType(DownloadsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ShelfPage), findsOneWidget);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      await tester.tap(find.text(l.language));
      await tester.pumpAndSettle();
      expect(find.byType(SimpleDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(l.settingsComicTranslation),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.settingsComicTranslation));
      await tester.pumpAndSettle();
      expect(find.text(l.comicTranslateMode500), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
