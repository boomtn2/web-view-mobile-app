import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../../../core/storage/comic_files.dart';
import '../../source/domain/book.dart';
import '../domain/comic_text.dart';

class ComicArchive {
  ComicArchive(this.chapter, this.language, this.pages);
  final ChapterContent chapter;
  final String language;
  final Map<String, ComicPageText> pages;
  bool get complete => chapter.images.every((url) => pages[url]?.bubbles.every((b) => b.translation != null) ?? false);
  Future<void> save() async {
    final file = await ComicFiles(chapter.url).file('chapter.json');
    await file.parent.create(recursive: true);
    await AppStorage.writeJson(file, {
      'chapter': chapter.toJson(),
      'language': language,
      'pages': [for (final p in pages.values) p.toJson()],
    });
  }

  static Future<ComicArchive?> read(File file) async {
    final j = await AppStorage.readJson(file);
    if (j is! Map) return null;
    try {
      final chapter = ChapterContent.fromJson(j['chapter'] as Map<String, dynamic>);
      final pages = <String, ComicPageText>{};
      for (final raw in j['pages'] as List) {
        final p = ComicPageText.fromJson(raw as Map<String, dynamic>);
        pages[p.url] = p;
      }
      return ComicArchive(chapter, j['language'] as String, pages);
    } catch (_) {
      return null;
    }
  }

  static Future<ComicArchive?> find(String url) async => read(await ComicFiles(url).file('chapter.json'));
  static Future<List<File>> history() async {
    final files = <File>[];
    await for (final dir in (await ComicFiles.root(false)).list()) {
      if (dir is! Directory) continue;
      final f = File(AppStorage.join(dir.path, 'chapter.json'));
      if (await f.exists()) files.add(f);
    }
    final times = {for (final f in files) f: await f.lastModified()};
    files.sort((a, b) => times[b]!.compareTo(times[a]!));
    return files;
  }
}
