import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/core/storage/comic_files.dart';
import 'package:webview/core/widgets/cached_image.dart';
import 'package:webview/features/comic/data/comic_translator.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/comic/presentation/comic_translate_cubit.dart';
import 'package:webview/features/comic/presentation/comic_view.dart';
import 'package:webview/features/reader/domain/reader_settings.dart';
import 'package:webview/l10n/l10n.dart';

class _TrackedImage extends OneFrameImageStreamCompleter {
  _TrackedImage(super.image);
  int listenersAdded = 0;

  @override
  void addListener(ImageStreamListener listener) {
    listenersAdded++;
    super.addListener(listener);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Reader decode limits physical width and preserves the offline original for OCR', () async {
    final root = await Directory.systemTemp.createTemp('reader-decode');
    addTearDown(() => root.delete(recursive: true));
    AppStorage.overrideRoot(root);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final picture = recorder.endRecording();
    final source = await picture.toImage(1600, 2400);
    picture.dispose();
    final png = (await source.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    source.dispose();
    await ComicFiles('chapter', download: true).save('large', () async => png);
    const provider = CachedNetworkImage('large', headers: {'Referer': 'chapter'});
    for (final (width, expected) in [(800, (800, 1200)), (2000, (1600, 2400))]) {
      final resized = ResizeImage(provider, width: width);
      final stream = resized.resolve(ImageConfiguration.empty);
      final frame = Completer<ImageInfo>();
      final listener = ImageStreamListener((info, _) => frame.complete(info), onError: frame.completeError);
      stream.addListener(listener);
      final info = await frame.future;
      expect((info.image.width, info.image.height), expected);
      info.dispose();
      stream.removeListener(listener);
      await resized.evict();
    }
    expect(await ImageFileCache.instance.bytes('large', provider.headers), png);
  });

  testWidgets('Resume and seek near the end without resolving intervening pages', (tester) async {
    final images = List.generate(100, (i) => 'page-$i');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => throw MissingPluginException(),
    );
    final pending = <String, Completer<ImageInfo>>{};
    final streams = <String, _TrackedImage>{};
    for (final url in images) {
      final frame = pending[url] = Completer<ImageInfo>();
      final provider = ResizeImage(CachedNetworkImage(url), width: tester.view.physicalSize.width.ceil());
      final cacheKey = await provider.obtainKey(ImageConfiguration.empty);
      imageCache.putIfAbsent(cacheKey, () => streams[url] = _TrackedImage(frame.future));
    }
    addTearDown(imageCache.clear);
    final key = GlobalKey<ComicReaderViewState>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => ComicTranslateCubit(ComicTranslator.instance),
          child: ComicReaderView(
            key: key,
            images: images,
            referer: 'chapter',
            theme: const ReaderSettings().theme,
            initialFraction: 0.9,
            padding: EdgeInsets.zero,
            onProgress: (_) {},
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(CustomScrollView), findsOneWidget);
    // The cache itself subscribes once before any page is built.
    bool resolved(String url) => streams[url]!.listenersAdded > 1;
    expect(images.where(resolved), contains('page-89'));
    expect(images.where(resolved).length, lessThan(10));
    expect(images.take(80).any(resolved), isFalse);
    final page = find.byKey(const ValueKey('page-89'));
    final y = tester.getTopLeft(page).dy;
    final image = await tester.runAsync(() => createTestImage(width: 100, height: 250));
    pending['page-88']!.complete(ImageInfo(image: image!));
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(page).dy, closeTo(y, 0.1));
    key.currentState!.jumpToFraction(1);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('page-99')), findsOneWidget);
    expect(images.take(80).any(resolved), isFalse);
  });

  testWidgets('Busy bubbles skip blur only while scrolling', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          children: const [
            SizedBox(height: 200),
            SizedBox(
              height: 120,
              child: ComicBubbleOverlay(
                bubble: ComicBubble(id: '1', box: Rect.zero, source: '', translation: 'Hello', busy: true),
              ),
            ),
            SizedBox(height: 1200),
          ],
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    final gesture = await tester.startGesture(const Offset(300, 400));
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('Hello'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('Bubble size follows text and available width on repeated layouts', (tester) async {
    Future<double> measure(String text, double width) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              height: 120,
              child: ComicBubbleOverlay(
                bubble: ComicBubble(id: '1', box: Rect.zero, source: '', translation: text),
              ),
            ),
          ),
        ),
      );
      return tester.widget<Text>(find.text(text)).style!.fontSize!;
    }

    const text = 'Đừng ngắt từ abcdefghijk';
    final small = await measure(text, 130);
    expect(await measure(text, 300), greaterThan(small));
    expect(await measure('OK', 130), greaterThan(small));
    expect(await measure(text, 130), small);
  });
}
