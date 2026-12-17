import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:piper_phonemize/piper_phonemize.dart' show extractEspeakNgData;

import '../../../../core/storage/app_storage.dart';

/// Cách một giọng đọc: độ biến thiên của mô hình VITS và có nhấn nhá theo câu không.
class SherpaProsody {
  const SherpaProsody({this.noiseScale = 0.667, this.noiseScaleW = 0.8, this.expressive = false});

  /// Biến thiên cao độ / âm sắc (mặc định của Piper 0.667). Cao hơn thì giọng bớt đều đều.
  final double noiseScale;

  /// Biến thiên độ dài âm (mặc định 0.8). Cao hơn thì nhịp đọc tự nhiên hơn.
  final double noiseScaleW;

  /// Đổi tốc độ và quãng nghỉ theo dấu câu, lời thoại (xem `prosodyFor`).
  final bool expressive;
}

/// Một giọng tiếng Việt chạy trên máy: có sẵn trong app ([bundled], nằm ở
/// `assets/tts/<id>/`) hoặc tải về máy — gói `.tar.bz2` của sherpa-onnx, hoặc
/// hai file rời [modelUrl] + [tokensUrl]. Giọng Piper chạy bằng sherpa-onnx, phiên âm bằng espeak-ng.
class SherpaVoice {
  const SherpaVoice({
    required this.id,
    required this.name,
    required this.sizeMb,
    this.recommended = false,
    this.bundled = false,
    this.hd = false,
    this.modelUrl,
    this.tokensUrl,
    this.sha256,
    this.prosody = const SherpaProsody(),
  });

  /// Tên gói trên trang phát hành tts-models của sherpa-onnx (hoặc id tự đặt cho giọng file rời).
  final String id;
  final String name;
  final int sizeMb;
  final bool recommended;
  final bool bundled;

  /// Bản chất lượng cao (mô hình gốc, không nén).
  final bool hd;
  final String? modelUrl;
  final String? tokensUrl;

  /// sha256 của file mô hình tải về (kiểm tra file không hỏng / không bị đổi).
  final String? sha256;
  final SherpaProsody prosody;

  String get assetDir => 'assets/tts/$id';

  String get url => 'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$id.tar.bz2';
}

/// Giọng tiếng Việt, đều có sẵn trong app (khai báo asset trong pubspec.yaml).
/// Giọng đầu là giọng mặc định khi máy không có giọng Việt.
///
/// Giọng Piper cộng đồng mang tên giọng Edge (Hoài My, Nam Minh), từ
/// huggingface.co/congchualong/piper-voices (sha256 hoaimy.onnx 9a2910a1…, namminh.onnx f986c2f5…),
/// nén int8 bằng tool/piper_to_sherpa_int8.py (`assets/tts/piper-*-int8/`).
/// Không rõ dữ liệu huấn luyện (có thể học từ giọng Microsoft Edge): cân nhắc trước khi phát hành.
///
/// Bản HD là chính mô hình gốc (fp32, không nén int8), tải về khi người dùng bấm tải: tiếng
/// trong hơn, ít rè, và chạy nhanh hơn bản int8 (nén động làm chậm ONNX Runtime trên CPU).
/// Kèm nhấn nhá: biến thiên giọng cao hơn, ngắt nghỉ theo dấu câu.
/// File nằm ở GitHub Release [_hdRelease], tạo bằng tool/piper_to_sherpa_fp32.py từ mô hình gốc trên.
const sherpaVietnameseVoices = [
  SherpaVoice(id: 'piper-hoaimy-int8', name: 'Hoài My', sizeMb: 19, recommended: true, bundled: true),
  SherpaVoice(id: 'piper-namminh-int8', name: 'Nam Minh', sizeMb: 19, bundled: true),
  SherpaVoice(
    id: 'piper-hoaimy-hd',
    name: 'Hoài My HD',
    sizeMb: 61,
    hd: true,
    modelUrl: '$_hdRelease/piper-hoaimy-hd.onnx',
    tokensUrl: '$_hdRelease/piper-hoaimy-hd-tokens.txt',
    sha256: '49e18bafe4d0d583facc7c1c616174a5029ce7251f059583e71e90a090e724cb',
    prosody: _expressive,
  ),
  SherpaVoice(
    id: 'piper-namminh-hd',
    name: 'Nam Minh HD',
    sizeMb: 61,
    hd: true,
    modelUrl: '$_hdRelease/piper-namminh-hd.onnx',
    tokensUrl: '$_hdRelease/piper-namminh-hd-tokens.txt',
    sha256: '7fe20ada6f1d34489f6ae58c20af34390e1751cf8dc226ac25045ffaa097e387',
    prosody: _expressive,
  ),
];

const _hdRelease = 'https://github.com/boomtn2/web-view-mobile-app/releases/download/tts-voices-hd-v1';

/// Nhấn nhá cho giọng HD: biến thiên cao hơn mặc định Piper (0.667 / 0.8) một chút —
/// cao quá thì giọng run, đọc sai dấu.
const _expressive = SherpaProsody(noiseScale: 0.75, noiseScaleW: 0.9, expressive: true);

/// Mọi giọng app biết.
const List<SherpaVoice> sherpaVoiceCatalog = sherpaVietnameseVoices;

SherpaVoice? sherpaVoiceById(String id) {
  for (final v in sherpaVoiceCatalog) {
    if (v.id == id) return v;
  }
  return null;
}

/// Đường dẫn các file của một giọng đã cài.
class SherpaModelFiles {
  const SherpaModelFiles({required this.model, required this.tokens, required this.espeakVoice});

  /// File mô hình VITS (Piper) `.onnx`.
  final String model;

  /// tokens.txt của Piper.
  final String tokens;

  /// Giọng espeak-ng dùng để phiên âm ('vi').
  final String espeakVoice;
}

/// Tình trạng tải một giọng.
class SherpaDownload {
  const SherpaDownload({this.progress, this.extracting = false});

  /// 0..1, null = chưa biết dung lượng.
  final double? progress;
  final bool extracting;
}

class _DigestSink implements Sink<crypto.Digest> {
  crypto.Digest? value;

  @override
  void add(crypto.Digest data) => value = data;

  @override
  void close() {}
}

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Quản lý giọng sherpa-onnx trên máy: giọng có sẵn trong app, tải, giải nén, xoá.
///
/// Mỗi giọng nằm ở `<app support>/sherpa_tts/<id>/` với file `voice.json`
/// ghi tên file mô hình. Chỉ giữ file mô hình và tokens: dữ liệu phiên âm
/// espeak-ng lấy từ gói piper_phonemize (dùng chung cho mọi giọng).
///
/// Giọng có sẵn ([SherpaVoice.bundled]) được chép từ asset ra thư mục trên
/// lần đầu dùng (sherpa-onnx cần đường dẫn file thật).
class SherpaVoiceManager extends ChangeNotifier {
  SherpaVoiceManager({HttpClient Function()? httpClient, this._assets}) : _httpClient = httpClient ?? HttpClient.new;

  /// Tăng khi đổi file giọng có sẵn trong app: chép lại bản mới.
  static const bundleVersion = 1;

  final HttpClient Function() _httpClient;
  final AssetBundle? _assets;
  final _copying = <String, Future<SherpaModelFiles>>{};

  final _installed = <String, SherpaModelFiles>{};
  final _downloads = <String, SherpaDownload>{};
  final _errors = <String, String>{};
  final _cancel = <String>{};
  Future<void>? _init;
  Future<String>? _espeak;

  /// Giọng dùng được ngay (có sẵn trong app hoặc đã tải), theo thứ tự trong [sherpaVoiceCatalog].
  List<SherpaVoice> get installed => [
    for (final v in sherpaVoiceCatalog)
      if (isInstalled(v.id)) v,
  ];

  bool isInstalled(String id) => (sherpaVoiceById(id)?.bundled ?? false) || _installed.containsKey(id);
  SherpaDownload? download(String id) => _downloads[id];
  String? error(String id) => _errors[id];

  /// File của giọng [id], chép từ asset nếu là giọng có sẵn chưa chép. Null nếu chưa tải.
  Future<SherpaModelFiles?> prepare(String id) async {
    await init();
    final ready = _installed[id];
    if (ready != null) return ready;
    final v = sherpaVoiceById(id);
    if (v == null || !v.bundled) return null;
    try {
      final files = await (_copying[id] ??= _copyBundled(v));
      _installed[id] = files;
      return files;
    } finally {
      _copying.remove(id)?.ignore(); // đã chờ ở trên
    }
  }

  Future<SherpaModelFiles> _copyBundled(SherpaVoice v) async {
    final assets = _assets ?? rootBundle;
    final dir = Directory(AppStorage.join((await _root()).path, v.id));
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final manifest = await assets.loadString('${v.assetDir}/voice.json', cache: false);
    final j = jsonDecode(manifest) as Map;
    for (final name in {
      '${j['model']}',
      for (final key in ['tokens'])
        if (j[key] != null) '${j[key]}',
    }) {
      final data = await assets.load('${v.assetDir}/$name');
      await File(AppStorage.join(dir.path, name))
          .writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    // Ghi sau cùng: thiếu 2 file này nghĩa là lần chép trước bị ngắt.
    await File(AppStorage.join(dir.path, 'voice.json')).writeAsString(manifest);
    await File(AppStorage.join(dir.path, '.bundle')).writeAsString('$bundleVersion');
    final files = await _readManifest(dir);
    if (files == null) throw const FormatException('voice.json');
    return files;
  }

  Future<void> init() => _init ??= _scan();

  Future<Directory> _root() => AppStorage.dir('sherpa_tts');

  Future<void> _scan() async {
    try {
      final root = await _root();
      // Dọn giọng cũ đã bỏ khỏi app (giọng có sẵn bản trước, giọng tải về, file tải dở).
      final keep = {for (final v in sherpaVoiceCatalog) v.id, ..._installed.keys, ..._downloads.keys};
      await for (final e in root.list()) {
        final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        if (!keep.contains(name.endsWith('.part') ? name.substring(0, name.length - 5) : name)) {
          await _deleteQuietly(e);
        }
      }
      for (final v in sherpaVoiceCatalog) {
        final dir = Directory(AppStorage.join(root.path, v.id));
        if (v.bundled) {
          final marker = File(AppStorage.join(dir.path, '.bundle'));
          if (!await marker.exists() || (await marker.readAsString()).trim() != '$bundleVersion') continue;
        }
        final files = await _readManifest(dir);
        if (files != null) _installed[v.id] = files;
      }
    } catch (e) {
      debugPrint('Sherpa: $e');
    }
    notifyListeners();
  }

  static Future<SherpaModelFiles?> _readManifest(Directory dir) async {
    final f = File(AppStorage.join(dir.path, 'voice.json'));
    if (!await f.exists()) return null;
    final j = jsonDecode(await f.readAsString());
    if (j is! Map) return null;
    final model = File(AppStorage.join(dir.path, '${j['model']}'));
    final tokens = File(AppStorage.join(dir.path, '${j['tokens']}'));
    if (!await model.exists() || !await tokens.exists()) return null;
    return SherpaModelFiles(model: model.path, tokens: tokens.path, espeakVoice: '${j['espeak'] ?? 'vi'}');
  }

  /// Thư mục dữ liệu espeak-ng (giải nén từ asset lần đầu dùng).
  Future<String> espeakDataDir() => _espeak ??= _extractEspeak().catchError((Object e, StackTrace st) {
    _espeak = null;
    Error.throwWithStackTrace(e, st);
  });

  Future<String> _extractEspeak() async {
    var dir = await extractEspeakNgData();
    if (!_espeakComplete(dir)) {
      // Lần trước bị ngắt giữa chừng: giải nén lại.
      await Directory(dir).delete(recursive: true);
      dir = await extractEspeakNgData();
    }
    return dir;
  }

  static bool _espeakComplete(String dir) =>
      ['phontab', 'phondata', 'phonindex', 'intonations', 'vi_dict'].every((f) => File('$dir/$f').existsSync());

  /// Tải và cài giọng [v]. Lỗi được ghi vào [error].
  Future<void> install(SherpaVoice v) async {
    if (v.bundled || _downloads.containsKey(v.id) || isInstalled(v.id)) return;
    _errors.remove(v.id);
    _cancel.remove(v.id);
    _downloads[v.id] = const SherpaDownload(progress: 0);
    notifyListeners();
    final root = await _root();
    final part = File(AppStorage.join(root.path, '${v.id}.part'));
    final dir = Directory(AppStorage.join(root.path, v.id));
    final client = _httpClient();
    try {
      final modelUrl = v.modelUrl;
      final tokensUrl = v.tokensUrl;
      if (modelUrl != null && tokensUrl != null) {
        // Giọng file rời: tải mô hình và tokens, tự ghi voice.json.
        await _fetch(client, v.id, modelUrl, part, sha256: v.sha256);
        if (await dir.exists()) await dir.delete(recursive: true);
        await dir.create(recursive: true);
        await _fetch(client, v.id, tokensUrl, File(AppStorage.join(dir.path, 'tokens.txt')), progress: false);
        await part.rename(AppStorage.join(dir.path, 'model.onnx'));
        await File(AppStorage.join(dir.path, 'voice.json'))
            .writeAsString(jsonEncode({'model': 'model.onnx', 'tokens': 'tokens.txt', 'espeak': 'vi'}));
      } else {
        await _fetch(client, v.id, v.url, part);
        _downloads[v.id] = const SherpaDownload(extracting: true);
        notifyListeners();
        final archive = part.path;
        final out = dir.path;
        await Isolate.run(() => extractSherpaVoice(archive, out));
      }
      final files = await _readManifest(dir);
      if (files == null) throw const FormatException('voice.json');
      _installed[v.id] = files;
    } on _Cancelled {
      await _deleteQuietly(dir);
    } catch (e) {
      debugPrint('Sherpa download ${v.id}: $e');
      _errors[v.id] = '$e';
      await _deleteQuietly(dir);
    } finally {
      client.close(force: true);
      await _deleteQuietly(part);
      _downloads.remove(v.id);
      _cancel.remove(v.id);
      notifyListeners();
    }
  }

  /// Tải [url] vào [out], báo tiến độ (nếu [progress]) cho giọng [id].
  /// Có [sha256] thì kiểm tra file tải về.
  Future<void> _fetch(
    HttpClient client,
    String id,
    String url,
    File out, {
    bool progress = true,
    String? sha256,
  }) async {
    final res = await (await client.getUrl(Uri.parse(url))).close();
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final total = res.contentLength;
    final sink = out.openWrite();
    final digest = _DigestSink();
    final hasher = sha256 == null ? null : crypto.sha256.startChunkedConversion(digest);
    var got = 0;
    var last = DateTime.now();
    try {
      await for (final chunk in res) {
        if (_cancel.contains(id)) throw const _Cancelled();
        sink.add(chunk);
        hasher?.add(chunk);
        got += chunk.length;
        final now = DateTime.now();
        if (progress && now.difference(last).inMilliseconds > 200) {
          last = now;
          _downloads[id] = SherpaDownload(progress: total > 0 ? got / total : null);
          notifyListeners();
        }
      }
    } finally {
      await sink.close();
    }
    if (_cancel.contains(id)) throw const _Cancelled();
    if (hasher != null) {
      hasher.close();
      if ('${digest.value}' != sha256!.toLowerCase()) throw const FormatException('File tải về bị hỏng (sai sha256)');
    }
  }

  void cancel(String id) {
    if (_downloads.containsKey(id)) _cancel.add(id);
  }

  /// Xoá giọng đã tải (giọng có sẵn trong app thì không xoá được).
  Future<void> remove(String id) async {
    if (sherpaVoiceById(id)?.bundled ?? false) return;
    _installed.remove(id);
    notifyListeners();
    final root = await _root();
    await _deleteQuietly(Directory(AppStorage.join(root.path, id)));
  }

  static Future<void> _deleteQuietly(FileSystemEntity e) async {
    try {
      if (await e.exists()) await e.delete(recursive: true);
    } catch (_) {}
  }
}

/// Giải nén gói giọng `.tar.bz2` của sherpa-onnx vào [outDir], chỉ lấy file
/// mô hình (.onnx), tokens.txt và cấu hình; bỏ qua espeak-ng-data đi kèm.
/// Ghi `voice.json` khi xong. Chạy trong isolate riêng (giải nén bzip2 nặng).
Future<void> extractSherpaVoice(String archive, String outDir) async {
  final out = Directory(outDir);
  if (await out.exists()) await out.delete(recursive: true);
  await out.create(recursive: true);
  String? model;
  String? tokens;
  String? config;
  final entries = File(archive).openRead().transform(bzip2Codec.decoder).transform(tarCodec.decoder);
  await for (final e in entries) {
    if (!e.isFile || e.name.contains('espeak-ng-data/')) continue;
    final name = e.name.split('/').last;
    final keep = name.endsWith('.onnx') || name == 'tokens.txt' || name.endsWith('.onnx.json') || name == 'MODEL_CARD';
    if (!keep) continue;
    await e.writeToFile('$outDir/$name');
    if (name.endsWith('.onnx')) model = name;
    if (name == 'tokens.txt') tokens = name;
    if (name.endsWith('.onnx.json')) config = name;
  }
  if (model == null || tokens == null) throw const FormatException('Gói giọng thiếu file mô hình');
  var espeak = 'vi';
  if (config != null) {
    try {
      final j = jsonDecode(await File('$outDir/$config').readAsString());
      if (j case {'espeak': {'voice': final String v}} when v.isNotEmpty) espeak = v;
    } catch (_) {}
  }
  await File('$outDir/voice.json').writeAsString(jsonEncode({'model': model, 'tokens': tokens, 'espeak': espeak}));
}
