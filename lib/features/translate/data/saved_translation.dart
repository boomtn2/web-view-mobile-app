import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/storage/app_storage.dart';
import '../../comic/data/comic_archive.dart';
import '../../source/domain/book.dart';
import 'translator.dart';

/// Keep the original and the latest complete translation together. Changing
/// the provider must not make a previously translated chapter disappear.
class SavedTranslation {
  const SavedTranslation._(this.chapter, {this.text, this.comic});
  final ChapterContent chapter;
  final List<String>? text;
  final ComicArchive? comic;
  bool get complete => comic?.complete ?? text != null;

  static Future<File> _file(String name) async =>
      File(AppStorage.join((await AppStorage.dir('translations')).path, '$name.json'));

  static Future<void> save(ChapterContent chapter, List<String> translated) async {
    if (chapter.isComic || chapter.paragraphs.isEmpty || translated.every((s) => s.trim().isEmpty)) return;
    await AppStorage.writeJson(await _file('chapter-${urlKey(chapter.url)}'), {
      'chapter': chapter.toJson(),
      'text': translated,
    });
  }

  static List<String>? _valid(Object? value) {
    if (value is! List || value.isEmpty || !value.every((v) => v is String)) return null;
    final lines = value.cast<String>();
    return lines.any((s) => s.trim().isNotEmpty) ? lines : null;
  }

  static Future<SavedTranslation?> _readText(String url) async {
    final json = await AppStorage.readJson(await _file('chapter-${urlKey(url)}'));
    if (json is! Map || json['chapter'] is! Map<String, dynamic>) return null;
    final lines = _valid(json['text']);
    if (lines == null) return null;
    final chapter = ChapterContent.fromJson(json['chapter'] as Map<String, dynamic>);
    if (chapter.url != url || chapter.isComic || chapter.paragraphs.isEmpty) return null;
    return SavedTranslation._(chapter, text: lines);
  }

  static Future<ChapterContent?> original(String url) async {
    try {
      final saved = await _readText(url);
      if (saved != null) return saved.chapter;
      final comic = await ComicArchive.find(url);
      if (comic != null && comic.chapter.url == url && comic.complete) return comic.chapter;
    } catch (_) {}
    return null;
  }

  static Future<SavedTranslation?> lookup(ChapterContent chapter, {String? language, String? legacyId}) async {
    try {
      if (chapter.isComic) {
        final archive = await ComicArchive.find(chapter.url);
        if (archive == null ||
            archive.chapter.url != chapter.url ||
            !listEquals(archive.chapter.images, chapter.images)) {
          return null;
        }
        if (!archive.pages.values.any((p) => p.bubbles.any((b) => b.translation != null))) return null;
        return SavedTranslation._(chapter, comic: archive);
      }
      final saved = await _readText(chapter.url);
      if (saved != null && listEquals(saved.chapter.paragraphs, chapter.paragraphs)) return saved;
      if (language == null || legacyId == null) return null;
      // Previous app versions used the provider, prompt and source as the file key.
      for (final id in {legacyId, 'codex', 'chatgpt'}) {
        final key = urlKey(
          [id, language, chapter.url, TranslatePrompts.forLanguage(language), ...chapter.paragraphs].join('\u0000'),
        );
        final lines = _valid(await AppStorage.readJson(await _file(key)));
        if (lines == null) continue;
        await save(chapter, lines);
        return SavedTranslation._(chapter, text: lines);
      }
    } catch (_) {
      // An unavailable or corrupt local file should not prevent reading the original.
    }
    return null;
  }
}
