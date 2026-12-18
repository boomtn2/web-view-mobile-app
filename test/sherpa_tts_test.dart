import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/tts/data/sherpa/sherpa_tts.dart';
import 'package:webview/features/tts/data/sherpa/sherpa_voices.dart';
import 'package:webview/features/tts/data/tts_engine.dart';
import 'package:webview/l10n/l10n.dart';

/// Các trình phát giả của một [SherpaTts] (nó dùng hai cái: một phát, một nạp
/// sẵn mẩu sau). Ghi lại file theo thứ tự thực sự phát ra tiếng; test gọi
/// [complete] khi trình phát đang phát "phát xong".
///
/// Giống just_audio thật: phát xong một file thì `playing` vẫn là true, và nạp
/// file mới khi `playing` là true thì phát luôn.
class _Players {
  final all = <_FakePlayer>[];

  /// File theo thứ tự được phát.
  final played = <String>[];
  _FakePlayer? playing;

  /// Số lần một mẩu bắt đầu kêu khi mẩu khác còn đang kêu.
  int overlaps = 0;

  AudioPlayer create() {
    final p = _FakePlayer(this);
    all.add(p);
    return p;
  }

  void complete() {
    final p = playing!;
    p._ended = true;
    p._state.add(ProcessingState.completed);
  }

  void _sound(_FakePlayer p) {
    if (all.any((o) => !identical(o, p) && o._audible)) overlaps++;
    played.add(p._file!);
    playing = p;
  }
}

class _FakePlayer extends Fake implements AudioPlayer {
  _FakePlayer(this._owner);

  final _Players _owner;
  final _state = StreamController<ProcessingState>.broadcast();
  String? _file;
  int loads = 0;
  bool _playing = false;
  bool _ended = false;

  bool get _audible => _playing && !_ended && _file != null;

  @override
  bool get playing => _playing;

  @override
  Stream<ProcessingState> get processingStateStream => _state.stream;

  @override
  Future<Duration?> setFilePath(String filePath, {Duration? initialPosition, bool preload = true, dynamic tag}) async {
    _file = filePath;
    _ended = false;
    loads++;
    _state.add(ProcessingState.ready);
    if (_playing) _owner._sound(this);
    return const Duration(seconds: 2);
  }

  @override
  Future<void> play() async {
    _playing = true;
    _ended = false;
    _owner._sound(this);
  }

  @override
  Future<void> pause() async => _playing = false;

  @override
  Future<void> stop() async {
    _playing = false;
    _state.add(ProcessingState.idle);
  }

  @override
  Future<void> dispose() async {}
}

/// Tổng hợp giả: ghi tên file theo nội dung để test biết mẩu nào đang phát.
class _FakeSynth implements SherpaSynthesizer {
  final texts = <String>[];
  final speeds = <double>[];
  final loaded = <String>[];
  final failing = <String>{};
  final silent = <String>{};
  Completer<void>? gate;

  @override
  Future<void> load(SherpaModelFiles files, {required String espeakDir, SherpaProsody? prosody}) async =>
      loaded.add(files.model);

  @override
  Future<double> synth(String text, {required double speed, required String outPath}) async {
    texts.add(text);
    speeds.add(speed);
    await gate?.future;
    if (failing.contains(text)) throw const FormatException('hỏng');
    if (silent.contains(text)) return 0;
    _paths[outPath] = text;
    return 1.5;
  }

  final _paths = <String, String>{};

  /// Nội dung của file đã tổng hợp.
  String textOf(String path) => _paths[path] ?? '?';

  @override
  void dispose() {}
}

/// Asset đọc thẳng từ thư mục dự án, đếm số lần đọc.
class _DiskAssets extends CachingAssetBundle {
  final loaded = <String>[];

  @override
  Future<ByteData> load(String key) async {
    loaded.add(key);
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

/// Cho phép HttpClient thật (TestWidgetsFlutterBinding thay bằng client giả).
class _RealHttp extends HttpOverrides {}

/// Danh sách giọng giả: [installedIds] coi như đã tải.
class _FakeVoices extends SherpaVoiceManager {
  _FakeVoices(this.installedIds);
  final Set<String> installedIds;

  @override
  Future<void> init() async {}

  @override
  bool isInstalled(String id) => installedIds.contains(id);

  @override
  List<SherpaVoice> get installed => [
    for (final v in sherpaVietnameseVoices)
      if (installedIds.contains(v.id)) v,
  ];

  @override
  Future<SherpaModelFiles?> prepare(String id) async =>
      isInstalled(id) ? SherpaModelFiles(model: '$id.onnx', tokens: 'tokens.txt', espeakVoice: 'vi') : null;

  @override
  Future<String> espeakDataDir() async => 'espeak';
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final voiceId = sherpaVietnameseVoices.first.id;

  late _Players player;
  late _FakeSynth synth;
  late SherpaTts tts;
  late int done;
  late List<String> errors;

  setUp(() {
    player = _Players();
    synth = _FakeSynth();
    done = 0;
    errors = [];
    tts =
        SherpaTts(
            voices: _FakeVoices({voiceId}),
            synthesizer: () async => synth,
            player: player.create,
            tempDir: () async => Directory.systemTemp,
          )
          ..onDone = (() => done++)
          ..onError = errors.add;
  });

  List<String> played() => player.played.map(synth.textOf).toList();

  test('đọc lần lượt từng mẩu, mẩu sau tổng hợp sẵn khi mẩu trước đang phát', () async {
    await tts.use(voiceId, speed: 1.25);
    expect(synth.loaded, ['$voiceId.onnx']);
    expect(await tts.enqueue('một'), isTrue);
    await tts.enqueue('hai');
    await _settle();
    expect(synth.texts, ['một', 'hai']);
    expect(synth.speeds, [1.25, 1.25]);
    expect(played(), ['một']);

    player.complete();
    await _settle();
    expect(done, 1);
    expect(played(), ['một', 'hai']);

    player.complete();
    await _settle();
    expect(done, 2);

    // Nạp lại cùng giọng thì không nạp lại mô hình.
    await tts.use(voiceId, speed: 1);
    expect(synth.loaded, hasLength(1));
  });

  test('mẩu sau được nạp sẵn vào trình phát thứ hai, hết mẩu trước là phát ngay', () async {
    await tts.use(voiceId, speed: 1);
    await tts.enqueue('một');
    await tts.enqueue('hai');
    await _settle();
    expect(player.all, hasLength(2));
    final first = player.playing!;
    final standby = player.all.firstWhere((p) => !identical(p, first));
    expect(synth.textOf(standby._file!), 'hai', reason: 'nạp sẵn khi "một" đang phát');

    player.complete();
    await _settle();
    expect(played(), ['một', 'hai']);
    expect(player.playing, same(standby));
    expect(standby.loads, 1, reason: 'không mở lại file khi tới lượt');

    // Mẩu thứ ba nạp vào trình phát vừa rảnh.
    await tts.enqueue('ba');
    await _settle();
    expect(synth.textOf(first._file!), 'ba');
    player.complete();
    await _settle();
    expect(played(), ['một', 'hai', 'ba']);
    expect(done, 2);
    expect(player.overlaps, 0, reason: 'không lúc nào hai mẩu cùng kêu');
    expect(player.all.where((p) => p._audible), [player.playing], reason: 'trình phát đã xong mẩu thì dừng hẳn');
  });

  test('dừng thì bỏ hàng đợi cũ, kể cả mẩu đang tổng hợp dở', () async {
    await tts.use(voiceId, speed: 1);
    synth.gate = Completer<void>();
    await tts.enqueue('cũ 1');
    await tts.enqueue('cũ 2');
    await _settle();
    expect(synth.texts, ['cũ 1'], reason: 'mỗi lần chỉ tổng hợp một mẩu');

    await tts.stop();
    await tts.enqueue('mới');
    synth.gate!.complete();
    synth.gate = null;
    await _settle();
    expect(synth.texts, ['cũ 1', 'mới']);
    expect(played(), ['mới']);
    expect(done, 0);
  });

  test('mẩu không có chữ đọc được thì báo xong ngay; mẩu lỗi thì báo lỗi rồi đọc tiếp', () async {
    await tts.use(voiceId, speed: 1);
    synth.silent.add('...');
    synth.failing.add('hỏng');
    await tts.enqueue('...');
    await tts.enqueue('hỏng');
    await tts.enqueue('tốt');
    await _settle();
    expect(done, 1);
    expect(errors, hasLength(1));
    expect(played(), ['tốt']);
  });

  test('chưa chọn giọng thì từ chối đọc', () async {
    expect(await tts.enqueue('x'), isFalse);
  });

  group('TtsEngine chọn giọng', () {
    // Máy đọc giả của hệ thống: không có giọng tiếng Việt.
    const channel = MethodChannel('flutter_tts');
    final systemCalls = <String>[];
    var systemHasVietnamese = false;
    setUp(() {
      systemCalls.clear();
      systemHasVietnamese = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        systemCalls.add(call.method);
        return call.method == 'isLanguageAvailable' ? systemHasVietnamese : 1;
      });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );

    test('máy không có giọng Việt: tự dùng giọng sherpa đã tải', () async {
      final engine = TtsEngine(
        sherpa: SherpaTts(
          voices: _FakeVoices({voiceId}),
          synthesizer: () async => synth,
          player: player.create,
          tempDir: () async => Directory.systemTemp,
        ),
      );
      final warning = await engine.configure(language: 'vi', speed: 1.5);
      expect(warning, isNull);
      expect(engine.activeSherpaVoice, voiceId);
      expect(await engine.enqueue('xin chào'), isTrue);
      await _settle();
      expect(synth.texts, ['xin chào']);
      expect(synth.speeds, [1.5]);
    });

    test('máy có giọng Việt: dùng giọng của máy dù đã tải giọng sherpa', () async {
      systemHasVietnamese = true;
      final engine = TtsEngine(
        sherpa: SherpaTts(
          voices: _FakeVoices({voiceId}),
          synthesizer: () async => synth,
          player: player.create,
          tempDir: () async => Directory.systemTemp,
        ),
      );
      expect(await engine.configure(language: 'vi'), isNull);
      expect(engine.activeSherpaVoice, isNull);
      await engine.enqueue('xin chào');
      expect(systemCalls, containsAll(['setLanguage', 'speak']));
      expect(synth.texts, isEmpty);
    });

    test('máy không có giọng Việt và chưa tải giọng nào: báo cho người dùng', () async {
      final engine = TtsEngine(sherpaVoices: _FakeVoices({}));
      final warning = await engine.configure(language: 'vi');
      expect(warning, L10n.current.ttsNoVietnameseVoice);
      expect(engine.activeSherpaVoice, isNull);
      expect(await engine.enqueue('xin chào'), isTrue);
      expect(systemCalls, contains('speak'));
    });

    test('chọn giọng sherpa chưa tải: dùng giọng mặc định và báo', () async {
      final other = sherpaVietnameseVoices[1].id;
      final engine = TtsEngine(sherpaVoices: _FakeVoices({}));
      final warning = await engine.configure(language: 'vi', voice: TtsVoice(other, 'vi-VN', sherpa: true).toMap());
      expect(warning, L10n.current.ttsSherpaVoiceMissing);
    });

    test('chọn hẳn giọng sherpa', () async {
      final other = sherpaVietnameseVoices[1].id;
      final engine = TtsEngine(
        sherpa: SherpaTts(
          voices: _FakeVoices({voiceId, other}),
          synthesizer: () async => synth,
          player: player.create,
          tempDir: () async => Directory.systemTemp,
        ),
      );
      await engine.configure(language: 'vi', voice: TtsVoice(other, 'vi-VN', sherpa: true).toMap());
      expect(engine.activeSherpaVoice, other);
      expect(synth.loaded, ['$other.onnx']);
    });
  });

  test('giọng có sẵn trong app: chép từ asset ra máy một lần, lần sau dùng luôn', () async {
    final root = Directory.systemTemp.createTempSync('sherpa_root');
    addTearDown(() => root.deleteSync(recursive: true));
    AppStorage.overrideRoot(root);
    // Hai giọng Hoài My, Nam Minh, đều có sẵn trong app. Thư mục giọng cũ đã bỏ thì được dọn.
    final bundled = sherpaVoiceCatalog.where((v) => v.bundled).toList();
    expect(bundled.map((v) => v.id), ['piper-hoaimy-int8', 'piper-namminh-int8']);
    final old = Directory('${root.path}/sherpa_tts/vifasttts-ngochuyen')..createSync(recursive: true);

    final assets = _DiskAssets();
    final m = SherpaVoiceManager(assets: assets);
    await m.init();
    expect(m.installed.map((v) => v.id), bundled.map((v) => v.id), reason: 'giọng có sẵn dùng được ngay');
    expect(old.existsSync(), isFalse);
    for (final v in bundled) {
      final files = await m.prepare(v.id);
      expect(files, isNotNull, reason: v.id);
      expect(File(files!.model).lengthSync(), greaterThan(5 << 20));
      expect(File(files.tokens).existsSync(), isTrue);
      expect(files.espeakVoice, 'vi');
    }
    final copies = assets.loaded.length;

    // Mở lại app: không chép lại.
    final again = SherpaVoiceManager(assets: assets);
    final files = await again.prepare(bundled.first.id);
    expect(files, isNotNull);
    expect(assets.loaded.length, copies);

    // Giọng có sẵn không xoá được; giọng không có trong danh mục thì không dùng được.
    await again.remove(bundled.first.id);
    expect(again.isInstalled(bundled.first.id), isTrue);
    expect(again.isInstalled('vifasttts-ngochuyen'), isFalse);
    expect(await again.prepare('vifasttts-ngochuyen'), isNull);
  });

  test('giọng tải thêm dạng file rời: tải mô hình + tokens, lỗi thì dọn sạch', () async {
    final root = Directory.systemTemp.createTempSync('sherpa_root');
    addTearDown(() => root.deleteSync(recursive: true));
    AppStorage.overrideRoot(root);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) {
      switch (req.uri.path) {
        case '/voice.onnx':
          req.response.add(List.filled(4096, 7));
        case '/tokens.txt':
          req.response.write('_ 0\n^ 1\n');
        default:
          req.response.statusCode = 404;
      }
      req.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    const good = 'test-voice';
    // Môi trường test chặn HttpClient (luôn trả 400): dùng client thật cho server cục bộ.
    final m = SherpaVoiceManager(httpClient: () => HttpOverrides.runWithHttpOverrides(HttpClient.new, _RealHttp()));
    await m.install(
      SherpaVoice(id: good, name: 'Thử', sizeMb: 1, modelUrl: '$base/voice.onnx', tokensUrl: '$base/tokens.txt'),
    );
    expect(m.error(good), isNull);
    expect(m.isInstalled(good), isTrue);
    final files = (await m.prepare(good))!;
    expect(File(files.model).lengthSync(), 4096);
    expect(File(files.tokens).readAsStringSync(), contains('^ 1'));

    const bad = 'test-missing';
    await m.install(
      SherpaVoice(id: bad, name: 'Hỏng', sizeMb: 1, modelUrl: '$base/none.onnx', tokensUrl: '$base/tokens.txt'),
    );
    expect(m.error(bad), contains('404'));
    expect(m.isInstalled(bad), isFalse);
    expect(Directory('${root.path}/sherpa_tts/$bad').existsSync(), isFalse);
    expect(File('${root.path}/sherpa_tts/$bad.part').existsSync(), isFalse);
  });

  test('giọng HD: tải mô hình + tokens, kiểm tra sha256; sai thì báo lỗi và dọn sạch', () async {
    final root = Directory.systemTemp.createTempSync('sherpa_root');
    addTearDown(() => root.deleteSync(recursive: true));
    AppStorage.overrideRoot(root);
    final model = List.filled(4096, 7);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) {
      switch (req.uri.path) {
        case '/v.onnx':
          req.response.add(model);
        case '/tokens.txt':
          req.response.write('_ 0\n^ 1\n');
        default:
          req.response.statusCode = 404;
      }
      req.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    final m = SherpaVoiceManager(httpClient: () => HttpOverrides.runWithHttpOverrides(HttpClient.new, _RealHttp()));
    SherpaVoice voice(String id, String hash) => SherpaVoice(
      id: id,
      name: 'HD',
      sizeMb: 1,
      hd: true,
      modelUrl: '$base/v.onnx',
      tokensUrl: '$base/tokens.txt',
      sha256: hash,
    );

    await m.install(voice('hd-ok', '${crypto.sha256.convert(model)}'));
    expect(m.error('hd-ok'), isNull);
    final files = (await m.prepare('hd-ok'))!;
    expect(File(files.model).readAsBytesSync(), model);

    await m.install(voice('hd-bad', '0' * 64));
    expect(m.error('hd-bad'), contains('sha256'));
    expect(m.isInstalled('hd-bad'), isFalse);
    expect(root.listSync(recursive: true).where((e) => e.path.contains('hd-bad')), isEmpty);
  });

  test('danh mục: bản HD của Hoài My, Nam Minh tải riêng, có nhấn nhá; bản có sẵn giữ nguyên', () {
    final hd = sherpaVoiceCatalog.where((v) => v.hd).toList();
    expect(hd.map((v) => v.id), ['piper-hoaimy-hd', 'piper-namminh-hd']);
    for (final v in hd) {
      expect(v.bundled, isFalse);
      expect(v.prosody.expressive, isTrue);
      expect(v.sha256, hasLength(64));
      expect(v.modelUrl, startsWith('https://github.com/'));
      expect(v.tokensUrl, endsWith('-tokens.txt'));
    }
    expect(sherpaVoiceById('piper-hoaimy-int8')!.prosody.expressive, isFalse);
  });

  test('giải nén gói giọng: chỉ lấy mô hình, tokens; ghi voice.json', () async {
    final src = Platform.environment['SHERPA_TEST_ARCHIVE'];
    if (src == null) return; // cần gói thật, chạy tay khi cần
    final out = Directory.systemTemp.createTempSync('sherpa_voice');
    await extractSherpaVoice(src, out.path);
    final names = out.listSync().map((e) => e.uri.pathSegments.last).toSet();
    expect(names, containsAll(['voice.json', 'tokens.txt']));
    expect(names.any((n) => n.endsWith('.onnx')), isTrue);
    expect(names.contains('espeak-ng-data'), isFalse);
    out.deleteSync(recursive: true);
  });
}
