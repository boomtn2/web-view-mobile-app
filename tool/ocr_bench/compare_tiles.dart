// Android debug only. Reads a local translation archive without saving OCR results.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:webview/core/storage/comic_files.dart';
import 'package:webview/features/comic/data/comic_archive.dart';
import 'package:webview/features/comic/data/comic_ocr.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  const key = String.fromEnvironment('CHAPTER_KEY');
  if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(key)) throw ArgumentError(key);
  final file = (await ComicArchive.history()).singleWhere((f) => f.parent.uri.pathSegments.contains(key));
  final archive = (await ComicArchive.read(file))!;
  final files = ComicFiles(archive.chapter.url);
  final reader = TextRecognizer(script: ComicOcr.scriptFor(archive.language));
  final tmp = await Directory.systemTemp.createTemp('compare_tiles');
  final pages = archive.pages.values.where((p) => p.height > p.width * 2 && p.bubbles.isNotEmpty).toList();
  const count = 12;
  try {
    for (var i = -1; i < count && pages.isNotEmpty; i++) {
      final page = pages[i < 0 ? 0 : i * pages.length ~/ count];
      final source = await files.image(page.url);
      if (!await source.exists()) continue;
      final bytes = await source.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      final tiles = ocrTiles(image.width, image.height);
      Future<List<String>> scan(bool split) async {
        final lines = <OcrLine>[];
        Future<List<int>>? next;
        for (var j = 0; j < (split ? tiles.length : 1); j++) {
          final input = split ? File('${tmp.path}/$j.png') : source;
          if (split) await input.writeAsBytes(await (next ?? ComicOcr.encodeRegion(image, tiles[j])));
          final reading = reader.processImage(InputImage.fromFilePath(input.path));
          if (split && j + 1 < tiles.length) next = ComicOcr.encodeRegion(image, tiles[j + 1]);
          for (final block in (await reading).blocks) {
            for (final line in block.lines) {
              lines.add(
                OcrLine(line.boundingBox, line.text, confidence: line.confidence).shift(split ? tiles[j].top : 0),
              );
            }
          }
        }
        return groupLines(split ? mergeTileLines(lines) : lines)
            .map((g) => g.text)
            .where((s) => !isNoiseText(s))
            .toList()
          ..sort();
      }

      final results = <bool, List<String>>{};
      final times = <bool, int>{};
      for (final split in [i.isEven, i.isOdd]) {
        final sw = Stopwatch()..start();
        results[split] = await scan(split);
        times[split] = sw.elapsedMilliseconds;
      }
      image.dispose();
      final a = results[false]!, b = results[true]!;
      debugPrint(
        'TILE_TEST $i ${page.width}x${page.height} full=${times[false]} split=${times[true]} '
        'groups=${a.length}/${b.length} same=${a.join("\n") == b.join("\n")}',
      );
    }
  } finally {
    await reader.close();
    await tmp.delete(recursive: true);
  }
  debugPrint('TILE_TEST done');
}
