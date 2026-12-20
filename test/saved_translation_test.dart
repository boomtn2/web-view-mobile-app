import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/comic/data/comic_archive.dart';
import 'package:webview/features/comic/data/comic_translator.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/comic/presentation/comic_translate_cubit.dart';
import 'package:webview/features/library/data/chapter_repository_impl.dart';
import 'package:webview/features/library/domain/library_repository.dart';
import 'package:webview/features/reader/presentation/reader_cubit.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/source/domain/novel_source.dart';
import 'package:webview/features/source/domain/plugin_repository.dart';
import 'package:webview/features/translate/data/saved_translation.dart';
import 'package:webview/features/translate/data/translator.dart';
import 'package:webview/features/translate/presentation/translate_cubit.dart';

class _Plugins extends Fake implements PluginRepository {
  @override
  NovelSource sourceForUrl(String url) => const MissingSource('example.com');
}

class _Library extends Fake implements LibraryRepository {
  @override
  Future<void> flush() async {}
  @override
  void recordChapter({
    required String bookUrl,
    required String bookTitle,
    required String chapterUrl,
    required String chapterTitle,
    double progress = 0,
  }) {}
}

void main() {
  const ch = ChapterContent(url: 'https://example.com/1', title: 'First', bookTitle: 'Book', paragraphs: ['Original']);
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('saved-translation');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
  });
  test('Download, restart and open in another engine, with automatic translation off', () async {
    await SavedTranslation.save(ch, ['Đã dịch']);
    final reopened = await ChapterRepositoryImpl(_Plugins()).get(ch.url);
    expect(reopened.paragraphs, ['Original']);
    final download = ChapterRepositoryImpl(_Plugins());
    final source = await download.fetchRemote(ch.url);
    await download.saveOffline(source);
    final reader = ReaderCubit(
      chapterUrl: ch.url,
      bookUrl: 'book',
      chapters: ChapterRepositoryImpl(_Plugins()),
      library: _Library(),
      plugins: _Plugins(),
      translationId: () => 'other',
    );
    final text = TranslateCubit(() => throw StateError('No translator needed'));
    addTearDown(reader.close);
    addTearDown(text.close);
    await reader.load();
    expect(reader.state.error, isNull);
    final saved = reader.state.saved;
    expect(saved?.complete, isTrue);
    text.openSaved(saved?.text, enabled: saved != null);
    expect(text.state.paragraphsFor(reader.state.chapter!), ['Đã dịch']);
    expect(text.running, isFalse);
    text.toggleOriginal();
    expect(text.state.paragraphsFor(reader.state.chapter!), ['Original']);
    text.openSaved(null, enabled: false);
    expect(text.state.enabled, isFalse);
    expect(text.state.translated, isNull);
  });
  test('Newest complete version wins, changed source cannot reuse an old translation', () async {
    await SavedTranslation.save(ch, ['version 1']);
    await SavedTranslation.save(ch, ['version 2']);
    await SavedTranslation.save(ch, []);
    expect((await SavedTranslation.lookup(ch))?.text, ['version 2']);
    final changed = ChapterContent.fromJson({
      ...ch.toJson(),
      'paragraphs': ['changed'],
    });
    expect(await SavedTranslation.lookup(changed), isNull);
  });
  test('Legacy translation migrates without another provider call', () async {
    final dir = await AppStorage.dir('translations');
    final key = urlKey(['codex', 'vi', ch.url, TranslatePrompts.forLanguage('vi'), ...ch.paragraphs].join('\u0000'));
    await AppStorage.writeJson(File(AppStorage.join(dir.path, '$key.json')), ['cũ']);
    expect((await SavedTranslation.lookup(ch, language: 'vi', legacyId: 'mirai-model'))?.text, ['cũ']);
    expect((await SavedTranslation.lookup(ch))?.text, ['cũ']);
  });
  test('Archived comic opens translated without OCR or a configured API', () async {
    const comic = ChapterContent(url: 'comic', title: 'Title', bookTitle: 'Book', paragraphs: [], images: ['image']);
    await ComicArchive(comic, 'zh', const {
      'image': ComicPageText(
        url: 'image',
        width: 100,
        height: 200,
        bubbles: [ComicBubble(id: '1.1', source: 'hi', translation: 'Xin chào', box: Rect.zero)],
      ),
    }).save();
    final saved = await SavedTranslation.lookup(comic);
    final worker = ComicTranslateCubit(ComicTranslator.instance);
    addTearDown(worker.close);
    worker.openSaved(saved?.comic, enabled: saved != null);
    expect(worker.state.showTranslation, isTrue);
    expect(worker.state.running, isFalse);
    expect(worker.state.translatedCount, 1);
    expect(worker.state.pages['image']!.bubbles.single.translation, 'Xin chào');
    worker.setShowOriginal(true);
    expect(worker.state.showTranslation, isFalse);
  });
}
