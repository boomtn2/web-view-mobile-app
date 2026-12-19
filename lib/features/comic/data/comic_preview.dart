import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../core/widgets/cached_image.dart';

Future<String> comicPreview(String url, String chapter) async {
  final bytes = await ImageFileCache.instance.bytes(url, {'Referer': chapter});
  return encodeComicPreview(bytes);
}

/// Bound upload size without changing the image stored for offline reading.
Future<String> encodeComicPreview(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (width, height) {
      final factor = (1024 / (width > height ? width : height)).clamp(0.0, 1.0);
      return ui.TargetImageSize(
        width: (width * factor).round().clamp(1, width),
        height: (height * factor).round().clamp(1, height),
      );
    },
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      return 'data:image/png;base64,${base64Encode(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes))}';
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
