import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/widgets/cached_image.dart';
import 'package:webview/core/widgets/paper/paper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Cover thumbnails never replace the full-size comic image', () {
    const original = CachedNetworkImage('https://example.org/a');
    const small = CachedNetworkImage('https://example.org/a', coverSize: (120, 168));
    const large = CachedNetworkImage('https://example.org/a', coverSize: (300, 420));
    expect({original, small, large}, hasLength(3));
    expect(small, const CachedNetworkImage('https://example.org/a', coverSize: (120, 168)));
  });
  for (final mode in ['light', 'dark']) {
    test('Paper assets match the nine-slice bounds ($mode)', () async {
      final sizes = {
        'page': const Size(360, 640),
        'nav': const Size(120, 72),
        'cloud': const Size(200, 124),
        'fret': const Size(280, 18),
        'seal': const Size(90, 90),
        'seal_jade': const Size(90, 90),
        'rule': const Size(640, 6),
        for (final style in PaperStyle.values)
          for (final variant in [0, 1]) '${style.name}_$variant': const Size(304, 224),
      };
      for (final entry in sizes.entries) {
        final key = 'assets/paper/${mode}_${entry.key}.webp';
        final buffer = await rootBundle.loadBuffer(key);
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        expect(Size(descriptor.width.toDouble(), descriptor.height.toDouble()), entry.value, reason: key);
        final codec = await descriptor.instantiateCodec();
        final frame = await codec.getNextFrame();
        frame.image.dispose();
        codec.dispose();
        descriptor.dispose();
        buffer.dispose();
      }
    });
  }
}
