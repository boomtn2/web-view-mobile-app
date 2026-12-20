import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/app/locale_cubit.dart';
import 'package:webview/app/router.dart';
import 'package:webview/app/settings_page.dart';
import 'package:webview/app/theme_mode_cubit.dart';
import 'package:webview/features/audiobook/presentation/audio_book_player.dart';
import 'package:webview/features/explore/presentation/explore_cubit.dart';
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
  _Library() : super(const LibraryState({}));
}

class _Downloads extends _Idle<DownloadState> implements DownloadCubit {
  _Downloads() : super(const DownloadState());
}

class _Prefs extends Fake implements ReaderSettingsRepository {}

void main() {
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
