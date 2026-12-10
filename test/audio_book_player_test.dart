import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:webview/features/audiobook/presentation/audio_book_player.dart';
import 'package:webview/features/library/domain/chapter_repository.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/source/domain/plugin.dart';
import 'package:webview/features/tts/data/listen_store.dart';

/// Trình phát giả: ghi lại link được mở, phát / hết bài theo lệnh của test.
class _FakePlayer extends Fake implements AudioPlayer {
  final _state = StreamController<PlayerState>.broadcast();
  final _duration = StreamController<Duration?>.broadcast();
  final opened = <String>[];
  final failing = <String>{};
  bool _playing = false;
  ProcessingState _ps = ProcessingState.idle;
  Duration _position = Duration.zero;

  void _emit() => _state.add(PlayerState(_playing, _ps));

  /// Bài đang phát chạy hết.
  void complete() {
    _ps = ProcessingState.completed;
    _emit();
  }

  @override
  Stream<PlayerState> get playerStateStream => _state.stream;
  @override
  Stream<Duration?> get durationStream => _duration.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => const Stream.empty();
  @override
  bool get playing => _playing;
  @override
  ProcessingState get processingState => _ps;
  @override
  Duration get position => _position;
  @override
  Duration? get duration => const Duration(minutes: 3);
  @override
  double get speed => 1;

  @override
  Future<Duration?> setAudioSource(
    AudioSource source, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    final url = (source as UriAudioSource).uri.toString();
    opened.add(url);
    if (failing.contains(url)) throw PlayerException(404, 'not found', null);
    _position = initialPosition ?? Duration.zero;
    _ps = ProcessingState.ready;
    _emit();
    _duration.add(const Duration(minutes: 3));
    return const Duration(minutes: 3);
  }

  @override
  Future<void> play() async {
    _playing = true;
    _emit();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _emit();
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _ps = ProcessingState.idle;
    _emit();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async => _position = position ?? Duration.zero;
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> dispose() async {}
}

class _FakeChapters extends Fake implements ChapterRepository {
  _FakeChapters(this.chapters);

  final Map<String, ChapterContent> chapters;

  @override
  Future<ChapterContent> get(String url, {bool refresh = false}) async =>
      chapters[url] ?? (throw StateError('no chapter $url'));

  @override
  void prefetch(String? url) {}
}

ChapterContent _chapter(int n, {String? audio, String? next}) => ChapterContent(
  url: 'https://x.test/c$n',
  bookTitle: 'Sách',
  title: 'Chương $n',
  paragraphs: const [],
  audioUrl: audio,
  nextUrl: next,
);

/// Chờ các Future / stream nội bộ chạy xong.
Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late _FakePlayer fake;
  late ListenStore store;

  AudioBookPlayer create(Map<String, ChapterContent> chapters) =>
      AudioBookPlayer(chapters: _FakeChapters(chapters), store: store, loadBook: (_) async => null, player: fake);

  setUp(() {
    fake = _FakePlayer();
    store = ListenStore();
  });

  test('lấy link mp3 từ trang chương khi mục lục không có, hết bài thì sang bài sau', () async {
    final player = create({'https://x.test/c2': _chapter(2, audio: 'https://cdn.test/2.mp3')});
    await player.playList(
      tracks: const [
        AudioTrack(title: 'Chương 1', chapterUrl: 'https://x.test/c1', audioUrl: 'https://cdn.test/1.mp3'),
        AudioTrack(title: 'Chương 2', chapterUrl: 'https://x.test/c2'),
      ],
      bookUrl: 'https://x.test/book',
      bookTitle: 'Sách',
    );
    await _settle();
    expect(fake.opened, ['https://cdn.test/1.mp3']);
    expect(player.state.status, AudioStatus.playing);

    fake.complete();
    await _settle();
    expect(fake.opened.last, 'https://cdn.test/2.mp3');
    expect(player.state.index, 1);
    expect(player.state.tracks[1].audioUrl, 'https://cdn.test/2.mp3');

    final entry = store.entryFor('https://x.test/book')!;
    expect(entry.audio, isTrue);
    expect(entry.chapterUrl, 'https://x.test/c2');
    await player.close();
  });

  test('hết danh sách mà chương cuối có nextUrl thì nối tiếp chương đó', () async {
    final player = create({
      'https://x.test/c1': _chapter(1, audio: 'https://cdn.test/1.mp3', next: 'https://x.test/c2'),
      'https://x.test/c2': _chapter(2, audio: 'https://cdn.test/2.mp3'),
    });
    await player.playList(
      tracks: const [AudioTrack(title: 'Chương 1', chapterUrl: 'https://x.test/c1')],
    );
    await _settle();
    fake.complete();
    await _settle();
    expect(player.state.tracks.length, 2);
    expect(player.state.tracks[1].title, 'Chương 2');
    expect(fake.opened.last, 'https://cdn.test/2.mp3');

    // Chương 2 không có chương sau: dừng, báo hết danh sách.
    fake.complete();
    await _settle();
    expect(player.state.status, AudioStatus.paused);
    expect(player.state.message, isNotNull);
    await player.close();
  });

  test('chương không có file âm thanh hoặc file hỏng thì báo lỗi', () async {
    final player = create({'https://x.test/c1': _chapter(1)});
    await player.playList(
      tracks: const [AudioTrack(title: 'Chương 1', chapterUrl: 'https://x.test/c1')],
    );
    await _settle();
    expect(player.state.status, AudioStatus.error);

    fake.failing.add('https://cdn.test/bad.mp3');
    await player.playList(
      tracks: const [AudioTrack(title: 'Hỏng', chapterUrl: 'https://x.test/c9', audioUrl: 'https://cdn.test/bad.mp3')],
    );
    await _settle();
    expect(player.state.status, AudioStatus.error);
    await player.close();
  });

  test('stop ẩn trình phát', () async {
    final player = create({});
    await player.playList(
      tracks: const [AudioTrack(title: 'A', chapterUrl: 'https://x.test/a', audioUrl: 'https://cdn.test/a.mp3')],
    );
    await _settle();
    await player.stop();
    expect(player.state.active, isFalse);
    await player.close();
  });

  test('audioUrl trong JSON của mục lục / chương và cờ audio của plugin', () {
    final ref = ChapterRef.fromJson({'title': 'C1', 'url': 'u', 'audioUrl': 'https://a/1.mp3'});
    expect(ref.audioUrl, 'https://a/1.mp3');
    expect(ChapterRef.fromJson(ref.toJson()).audioUrl, 'https://a/1.mp3');
    expect(ChapterRef.fromJson({'title': 'C', 'url': 'u'}).toJson().containsKey('audioUrl'), isFalse);

    final c = ChapterContent.fromJson({'url': 'u', 'title': 't', 'bookTitle': 'b', 'audioUrl': 'https://a/2.mp3'});
    expect(c.audioUrl, 'https://a/2.mp3');
    expect(c.paragraphs, isEmpty);

    final m = PluginManifest.fromJson({
      'id': 'x',
      'name': 'X',
      'baseUrl': 'https://x.test',
      'audio': true,
      'scripts': {'bookList': 'a.js', 'bookDetail': 'b.js', 'chapter': 'c.js'},
    });
    expect(m.audio, isTrue);
  });

  test('ListenEntry lưu vị trí nghe file âm thanh', () {
    final e = ListenEntry(
      bookUrl: 'b',
      bookTitle: 'B',
      chapterUrl: 'c',
      chapterTitle: 'C',
      paragraph: 0,
      totalParagraphs: 3,
      translated: false,
      updatedAt: DateTime(2026),
      audio: true,
      positionMs: 30000,
      durationMs: 120000,
    );
    final back = ListenEntry.fromJson(e.toJson());
    expect(back.audio, isTrue);
    expect(back.positionMs, 30000);
    expect(back.fraction, 0.25);
  });
}
