import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
      imageCache.putIfAbsent(CachedNetworkImage(url), () => streams[url] = _TrackedImage(frame.future));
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
