import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview/features/comic/data/comic_ocr.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  final root = await getApplicationCacheDirectory();
  for (final name in const String.fromEnvironment('OCR_IMAGES').split(',')) {
    if (!RegExp(r'^[a-f0-9]{16}\.img$').hasMatch(name)) throw ArgumentError(name);
    final bytes = await File('${root.path}/images/$name').readAsBytes();
    for (var i = 0; i < 8; i++) {
      final watch = Stopwatch()..start();
      final codec = await ui.instantiateImageCodec(bytes);
      final src = (await codec.getNextFrame()).image;
      codec.dispose();
      final w = src.width, h = src.height;
      await src.toByteData();
      final decode = watch.elapsedMicroseconds;
      var n = 0;
      final regions = ocrTiles(w, h);
      if (regions.length > 1) {
        for (final r in regions) {
          n += (await ComicOcr.encodeRegion(src, r)).length;
        }
      }
      final tiles = watch.elapsedMicroseconds;
      final full = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
      n += (await ComicOcr.encodeRegion(src, full, maxSide: 640)).length;
      final total = watch.elapsedMicroseconds;
      src.dispose();
      debugPrint(
        'OCR_BENCH $i ${w}x$h decode_us=$decode tiles_us=${tiles - decode} preview_us=${total - tiles} bytes=$n',
      );
    }
  }
}
