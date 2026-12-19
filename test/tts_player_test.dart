import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/library/domain/chapter_repository.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/tts/data/listen_store.dart';
import 'package:webview/features/tts/data/tts_engine.dart';
import 'package:webview/features/tts/presentation/tts_player.dart';

/// Máy đọc giả: ghi lại lệnh; [configure] cho giọng sherpa chờ [loading] (nạp giọng chậm).
class _FakeEngine extends Fake implements TtsEngine {
  final log = <String>[];
  Completer<void>? loading;

  @override
  VoidCallback? onDone;

  @override
  void Function(String message)? onError;

  @override
  Future<String?> configure({
    required String language,
    Map<String, String>? voice,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    log.add('configure ${voice?['name'] ?? 'máy'}');
    if (voice?['engine'] == TtsVoice.sherpaEngine) await loading?.future;
    return null;
  }

  @override
  void resetLanguage() {}

  @override
  Future<bool> enqueue(String text) async {
    log.add('enqueue $text');
    return true;
  }

  @override
  Future<void> stop() async => log.add('stop');

  @override
  Future<void> dispose() async {}
}

class _NoChapters extends Fake implements ChapterRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Đọc thoại giữ đúng khung khi chia nhỏ câu và chuyển khung lúc tạm dừng', () async {
    final engine = _FakeEngine();
    final player = TtsPlayer(
      chapters: _NoChapters(),
      store: ListenStore(),
      translators: () => throw UnimplementedError(),
      sourceLanguageOf: (_) => 'vi',
      engine: engine,
    );
    addTearDown(player.close);
    const chapter = ChapterContent(url: 'c', bookTitle: 'Sách', title: 'C', paragraphs: []);
    await player.startReview(
      chapter,
      ['Đầu.', 'Đây là một câu rất dài. ' * 24, 'Cuối.'],
      'piper-namminh-int8',
      fromParagraph: 1,
    );
    expect(player.state.paragraph, 1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    engine.onDone?.call();
    expect(player.state.paragraph, 1);
    await player.pause();
    await player.seekReview(2);
    expect(player.state.paragraph, 2);
    expect(player.state.playing, isFalse);
    await player.play();
    expect(engine.log.last, 'enqueue Cuối.');
    await player.stop();
  });

  test('Review dùng giọng local và không ghi đè lịch sử chương', () async {
    final engine = _FakeEngine();
    final player = TtsPlayer(
      chapters: _NoChapters(),
      store: ListenStore(),
      translators: () => throw UnimplementedError(),
      sourceLanguageOf: (_) => 'zh',
      engine: engine,
    );
    addTearDown(player.close);
    const chapter = ChapterContent(url: 'c1', bookTitle: 'Sách', title: 'Chương 1', paragraphs: ['Gốc'], nextUrl: 'c2');
    await player.startReview(chapter, ['Lời kể.'], 'piper-hoaimy-int8');
    expect(player.state.playing, isTrue);
    expect(player.state.chapter!.nextUrl, isNull);
    expect(engine.log, contains('configure piper-hoaimy-int8'));
    expect(engine.log.last, 'enqueue Lời kể.');
    await player.pause();
    expect(player.state.playing, isFalse);
    await player.play();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    engine.onDone?.call();
    await Future<void>.delayed(Duration.zero);
    expect(player.state.active, isFalse);
    expect(player.store.history, isEmpty);
  });

  test('đổi giọng khi đang đọc: dừng hẳn giọng cũ, nạp xong mới đọc tiếp bằng giọng mới', () async {
    final engine = _FakeEngine();
    final player = TtsPlayer(
      chapters: _NoChapters(),
      store: ListenStore(),
      translators: () => throw UnimplementedError(),
      sourceLanguageOf: (_) => 'vi',
      engine: engine,
    );
    await player.start(
      chapter: const ChapterContent(url: 'c1', bookTitle: 'Sách', title: 'Chương một', paragraphs: []),
      paragraphs: const ['Đoạn một.', 'Đoạn hai.', 'Đoạn ba.', 'Đoạn bốn.'],
    );
    expect(player.state.playing, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200)); // qua khoảng bỏ qua "xong" muộn

    engine
      ..loading = Completer<void>()
      ..log.clear();
    final switching = player.setVoice('vi', const TtsVoice('piper-namminh-int8', 'vi-VN', sherpa: true));
    await Future<void>.delayed(Duration.zero);
    expect(engine.log, ['stop', 'configure piper-namminh-int8']);

    // Giọng máy báo đọc xong một mẩu trong lúc giọng mới còn đang nạp: không được xếp thêm mẩu nào.
    engine.onDone?.call();
    await Future<void>.delayed(Duration.zero);
    expect(engine.log.where((e) => e.startsWith('enqueue')), isEmpty);
    expect(player.state.status, TtsStatus.loading);

    final index = player.state.index;
    engine.loading!.complete();
    await switching;
    expect(player.state.playing, isTrue);
    expect(player.state.index, index);
    expect(engine.log.skip(2).first, 'stop');
    expect(engine.log.where((e) => e.startsWith('enqueue')).first, 'enqueue ${player.state.chunks[index].text}');
    await player.close();
  });
}
