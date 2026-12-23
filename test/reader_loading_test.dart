import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/features/comic/presentation/comic_translate_cubit.dart';
import 'package:webview/features/library/domain/chapter_repository.dart';
import 'package:webview/features/library/domain/library_repository.dart';
import 'package:webview/features/reader/presentation/chapter_switch.dart';
import 'package:webview/features/reader/presentation/reader_cubit.dart';
import 'package:webview/features/reader/presentation/widgets/reader_panels.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/source/domain/plugin_repository.dart';
import 'package:webview/features/translate/presentation/translate_cubit.dart';
import 'package:webview/l10n/app_localizations.dart';

class _Repo extends Fake implements ChapterRepository, LibraryRepository {
  final pending = <Completer<ChapterContent>>[];
  final recorded = <String>[];
  @override
  Future<ChapterContent> get(String url, {bool refresh = false}) {
    final request = Completer<ChapterContent>();
    pending.add(request);
    return request.future;
  }

  @override
  void prefetch(String? url) {}
  @override
  Future<void> flush() async {}
  @override
  void recordChapter({
    required String bookUrl,
    required String bookTitle,
    required String chapterUrl,
    required String chapterTitle,
    double progress = 0,
  }) => recorded.add(chapterUrl);
}

class _Plugins extends Fake implements PluginRepository {}

class _TextJob extends Fake implements TranslateCubit {
  @override
  bool running = false;
  @override
  void cancel() => running = false;
}

class _ComicJob extends Fake implements ComicTranslateCubit {
  @override
  ComicTranslateState state = const ComicTranslateState();
  @override
  void cancel() => state = state.copyWith(running: false);
}

void main() {
  late _Repo repo;
  late ReaderCubit reader;
  const first = ChapterContent(url: 'a', title: 'A', bookTitle: 'Book', paragraphs: [], nextUrl: 'b');
  const second = ChapterContent(url: 'b', title: 'B', bookTitle: 'Book', paragraphs: []);
  setUp(() {
    repo = _Repo();
    reader = ReaderCubit(chapterUrl: 'a', bookUrl: 'book', chapters: repo, library: repo, plugins: _Plugins());
    addTearDown(reader.close);
  });
  for (final isComic in [true, false]) {
    testWidgets('Chapter switch waits for confirmation and ignores duplicate taps (comic=$isComic)', (tester) async {
      final initial = reader.load(progress: .45);
      repo.pending.single.complete(first);
      await initial;
      final text = _TextJob()..running = !isComic;
      final comic = _ComicJob()..state = ComicTranslateState(running: isComic);
      final guard = ChapterSwitch();
      final dismissed = Completer<void>();
      var adRequests = 0;
      var restored = 0;
      final l = lookupAppLocalizations(const Locale('vi'));
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<ReaderCubit>.value(value: reader),
            RepositoryProvider<TranslateCubit>.value(value: text),
            RepositoryProvider<ComicTranslateCubit>.value(value: comic),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () {
                    guard.goTo(
                      c,
                      'b',
                      fromEnd: true,
                      onStay: () => restored++,
                      beforeNext: () {
                        adRequests++;
                        return isComic ? dismissed.future : null;
                      },
                    );
                    guard.goTo(c, 'c');
                  },
                  child: const Text('switch'),
                ),
              ),
            ),
          ),
        ),
      );
      for (final choice in [l.stayAndTranslate, null, l.cancelAndSwitch]) {
        await tester.tap(find.text('switch'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(repo.pending, hasLength(1));
        expect(reader.state.url, 'a');
        expect(reader.state.startFraction, .45);
        expect(text.running || comic.state.running, isTrue);
        if (choice == null) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.text(choice));
        }
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        if (choice != l.cancelAndSwitch) expect(adRequests, 0);
      }
      expect(adRequests, 1);
      if (isComic) {
        await tester.tap(find.text('switch'));
        await tester.pump();
        expect(adRequests, 1);
        expect(repo.pending, hasLength(1));
        dismissed.complete();
        await tester.pump();
      }
      expect(restored, 2);
      expect(text.running || comic.state.running, isFalse);
      expect(repo.pending, hasLength(2));
      expect(reader.state.url, 'b');
      repo.pending.last.complete(second);
      await tester.pump();
      expect(reader.state.startFraction, 1);
      expect(reader.state.chapter, second);
    });
  }
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: reader,
                    child: const Scaffold(body: Stack(children: [ReaderLoadingOverlay()])),
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('Cancel first load exits and ignores late chapter', (tester) async {
    final request = reader.load();
    await open(tester);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    repo.pending.single.complete(first);
    await request;
    expect(repo.recorded, isEmpty);
  });
  testWidgets('Next blocks repeated navigation, Back and Cancel restore progress', (tester) async {
    final request = reader.load(progress: .45);
    repo.pending.single.complete(first);
    await request;
    await open(tester);
    reader.goTo('b');
    reader.goTo('b');
    reader.goTo('c');
    await reader.load(refresh: true);
    expect(repo.pending, hasLength(2));
    await tester.pump();
    expect(find.text('Đang mở chương sau…'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(reader.state.url, 'a');
    expect(reader.state.startFraction, .45);
    expect(find.byType(ReaderLoadingOverlay), findsOneWidget);
    reader.goTo('b');
    await tester.pump();
    repo.pending[1].complete(second);
    await tester.pump();
    expect(reader.state.loading, isTrue);
    expect(reader.state.chapter, first);
    await tester.tap(find.text('Huỷ'));
    await tester.pump();
    repo.pending[2].completeError(Exception('late'));
    await tester.pump();
    expect(reader.state.error, isNull);
    expect(reader.state.loading, isFalse);
    expect(repo.recorded, ['a']);
    reader.goTo('b');
    repo.pending.last.complete(second);
    await tester.pump();
    expect(reader.state.chapter, second);
    expect(repo.recorded, ['a', 'b']);
  });
}
