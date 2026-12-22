import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/library/data/library_repository_impl.dart';
import 'package:webview/features/library/domain/library_book.dart';
import 'package:webview/features/library/domain/library_repository.dart';
import 'package:webview/features/library/presentation/history_page.dart';
import 'package:webview/features/library/presentation/library_cubit.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/translate/data/saved_translation.dart';
import 'package:webview/features/tts/data/listen_store.dart';
import 'package:webview/l10n/l10n.dart';

void main() {
  final repo = LibraryRepositoryImpl();
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('book-history');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final first = LibraryRepositoryImpl();
    await first.init();
    for (final n in [1, 2, 1]) {
      first.recordChapter(
        bookUrl: 'book',
        bookTitle: 'Alice',
        chapterUrl: 'c$n',
        chapterTitle: 'Chapter $n',
        progress: 0.35,
      );
    }
    await first.flush();
    await SavedTranslation.save(
      const ChapterContent(url: 'c2', bookTitle: 'Alice', title: 'Chapter 2', paragraphs: ['cat']),
      ['mèo'],
    );
    await repo.init();
  });

  test('History preserves titles and recent order across restarts without duplicate downloads', () async {
    final book = repo.books['book']!;
    expect(book.read.toList(), ['c2', 'c1']);
    expect(book.chapterTitles, {'c1': 'Chapter 1', 'c2': 'Chapter 2'});
    expect(book.downloaded, isEmpty);
    expect((await SavedTranslation.original('c2'))?.title, 'Chapter 2');
    expect(book.withoutHistory().chapterTitles, isEmpty);
    final legacy = LibraryBook.fromJson(book.toJson()..remove('chapterTitles'));
    expect(legacy.read, book.read);
    expect(legacy.chapterTitles, isEmpty);
  });

  test('Continue reading selects the latest eligible book and history is cached per state', () {
    final books = {
      for (final n in [2, 3, 1])
        'b$n': LibraryBook(
          url: 'b$n',
          title: 'Book $n',
          addedAt: DateTime(2025, 1, n),
          lastReadAt: DateTime(2025, 1, n),
          lastChapterUrl: 'c$n',
          downloaded: n == 3 ? const {} : {'c$n'},
        ),
    };
    final state = LibraryState(books);
    expect(state.latestForReading(offline: false)?.url, 'b3');
    expect(state.latestForReading(offline: true)?.url, 'b2');
    expect(state.history, same(state.history));
    expect(state.history.map((b) => b.url), ['b3', 'b2', 'b1']);
    expect(LibraryState({}).history, isEmpty);
  });

  testWidgets('Hidden history does not build lists and restores the selected tab', (tester) async {
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => LibraryCubit(repo),
        child: MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, active, _) => TickerMode(enabled: active, child: const HistoryPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TabBarView), findsNothing);
    enabled.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theo bộ'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    enabled.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Alice', skipOffstage: false), findsNothing);
    enabled.value = true;
    await tester.pumpAndSettle();
    expect(find.text('2 chương đã đọc'), findsOneWidget);
  });

  testWidgets('Choose a chapter by book and resume at the saved position', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var listenCreated = false;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => RepositoryProvider(
            create: (_) {
              listenCreated = true;
              return ListenStore();
            },
            child: const HistoryPage(),
          ),
        ),
        GoRoute(
          path: '/read',
          builder: (_, state) => Scaffold(body: Text(state.uri.queryParameters.toString())),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<LibraryRepository>.value(
        value: repo,
        child: BlocProvider(
          create: (_) => LibraryCubit(repo),
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('vi'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theo bộ'));
    await tester.pumpAndSettle();
    expect(listenCreated, isFalse);
    expect(find.text('2 chương đã đọc'), findsOneWidget);
    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Chapter 1')).dy, lessThan(tester.getTopLeft(find.text('Chapter 2')).dy));
    await tester.tap(find.text('Chapter 1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('url: c1'), findsOneWidget);
    expect(find.textContaining('p: 0.3500'), findsOneWidget);
  });
}
