import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/storage/app_storage.dart';

/// Chỗ nghe dở của một truyện.
class ListenEntry {
  const ListenEntry({
    required this.bookUrl,
    required this.bookTitle,
    required this.chapterUrl,
    required this.chapterTitle,
    required this.paragraph,
    required this.totalParagraphs,
    required this.translated,
    required this.updatedAt,
    this.audio = false,
    this.positionMs = 0,
    this.durationMs = 0,
  });

  factory ListenEntry.fromJson(Map<String, dynamic> j) => ListenEntry(
    bookUrl: j['bookUrl'] as String? ?? '',
    bookTitle: j['bookTitle'] as String? ?? '',
    chapterUrl: j['chapterUrl'] as String? ?? '',
    chapterTitle: j['chapterTitle'] as String? ?? '',
    paragraph: (j['paragraph'] as num?)?.toInt() ?? 0,
    totalParagraphs: (j['total'] as num?)?.toInt() ?? 0,
    translated: j['translated'] == true,
    updatedAt: DateTime.fromMillisecondsSinceEpoch((j['at'] as num?)?.toInt() ?? 0),
    audio: j['audio'] == true,
    positionMs: (j['pos'] as num?)?.toInt() ?? 0,
    durationMs: (j['dur'] as num?)?.toInt() ?? 0,
  );

  /// Khoá: url truyện, hoặc url chương nếu không biết truyện.
  final String bookUrl;
  final String bookTitle;
  final String chapterUrl;
  final String chapterTitle;

  /// Đoạn đang nghe (-1 = tiêu đề).
  final int paragraph;
  final int totalParagraphs;

  /// Đang nghe bản dịch.
  final bool translated;
  final DateTime updatedAt;

  /// Nghe file âm thanh của chương (truyện audio), không phải giọng đọc máy.
  final bool audio;

  /// Vị trí / độ dài file âm thanh (chỉ khi [audio]).
  final int positionMs;
  final int durationMs;

  String get key => bookUrl.isNotEmpty ? bookUrl : chapterUrl;

  double get fraction => audio
      ? (durationMs <= 0 ? 0 : (positionMs / durationMs).clamp(0.0, 1.0))
      : totalParagraphs <= 0
      ? 0
      : (paragraph.clamp(0, totalParagraphs) / totalParagraphs);

  Map<String, dynamic> toJson() => {
    'bookUrl': bookUrl,
    'bookTitle': bookTitle,
    'chapterUrl': chapterUrl,
    'chapterTitle': chapterTitle,
    'paragraph': paragraph,
    'total': totalParagraphs,
    'translated': translated,
    'at': updatedAt.millisecondsSinceEpoch,
    if (audio) ...{'audio': true, 'pos': positionMs, 'dur': durationMs},
  };
}

/// Cài đặt giọng đọc.
class TtsPrefs {
  const TtsPrefs({
    this.speed = 1.0,
    this.pitch = 1.0,
    this.voices = const {},
    this.autoNext = true,
    this.audioSpeed = 1.0,
  });

  factory TtsPrefs.fromJson(Map<String, dynamic> j) => TtsPrefs(
    speed: ((j['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0),
    pitch: ((j['pitch'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
    voices: {
      for (final e in ((j['voices'] as Map?) ?? const {}).entries)
        if (e.value is Map) '${e.key}': Map<String, String>.from((e.value as Map).map((k, v) => MapEntry('$k', '$v'))),
    },
    autoNext: j['autoNext'] != false,
    audioSpeed: ((j['audioSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0),
  );

  /// Tốc độ so với bình thường (1.0).
  final double speed;
  final double pitch;

  /// Giọng đã chọn theo ngôn ngữ ('vi' / 'zh'): {name, locale}.
  final Map<String, Map<String, String>> voices;

  /// Hết chương thì tự đọc chương sau.
  final bool autoNext;

  /// Tốc độ phát file âm thanh (truyện audio), tách riêng với giọng đọc máy.
  final double audioSpeed;

  TtsPrefs copyWith({
    double? speed,
    double? pitch,
    Map<String, Map<String, String>>? voices,
    bool? autoNext,
    double? audioSpeed,
  }) => TtsPrefs(
    speed: speed ?? this.speed,
    pitch: pitch ?? this.pitch,
    voices: voices ?? this.voices,
    autoNext: autoNext ?? this.autoNext,
    audioSpeed: audioSpeed ?? this.audioSpeed,
  );

  Map<String, dynamic> toJson() => {
    'speed': speed,
    'pitch': pitch,
    'voices': voices,
    'autoNext': autoNext,
    'audioSpeed': audioSpeed,
  };
}

/// Lưu lịch sử nghe (mới nhất trước, tối đa [maxEntries]) và cài đặt giọng đọc.
/// Ghi gộp: nhiều lần cập nhật liên tiếp chỉ ghi file một lần.
class ListenStore {
  static const maxEntries = 60;

  final _entries = <String, ListenEntry>{};
  final _changes = StreamController<List<ListenEntry>>.broadcast();
  TtsPrefs prefs = const TtsPrefs();

  File? _historyFile;
  File? _prefsFile;
  Timer? _saveTimer;

  final ready = ValueNotifier(false);
  late final Future<void> _ready = _load();
  Future<void> init() => _ready;

  Future<void> _load() async {
    try {
      final root = (await AppStorage.root()).path;
      _historyFile = File(AppStorage.join(root, 'listen_history.json'));
      _prefsFile = File(AppStorage.join(root, 'tts_prefs.json'));
      final h = await AppStorage.readJson(_historyFile!);
      if (h is List) {
        for (final e in h.whereType<Map<Object?, Object?>>()) {
          final entry = ListenEntry.fromJson(Map<String, dynamic>.from(e));
          if (entry.chapterUrl.isNotEmpty) _entries[entry.key] = entry;
        }
      }
      final p = await AppStorage.readJson(_prefsFile!);
      if (p is Map) prefs = TtsPrefs.fromJson(Map<String, dynamic>.from(p));
    } catch (_) {
      // Dữ liệu hỏng: bắt đầu lại từ trống, không làm hỏng app.
    } finally {
      ready.value = true;
    }
  }

  /// Mới nhất trước.
  List<ListenEntry> get history => _entries.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Stream<List<ListenEntry>> watch() => _changes.stream;

  ListenEntry? entryFor(String bookUrl) => _entries[bookUrl];

  void record(ListenEntry e) {
    _entries[e.key] = e;
    if (_entries.length > maxEntries) {
      final oldest = history.skip(maxEntries).map((x) => x.key).toList();
      oldest.forEach(_entries.remove);
    }
    _changes.add(history);
    _scheduleSave();
  }

  void remove(String key) {
    if (_entries.remove(key) != null) {
      _changes.add(history);
      _scheduleSave();
    }
  }

  void clear() {
    _entries.clear();
    _changes.add(const []);
    _scheduleSave();
  }

  void savePrefs(TtsPrefs p) {
    prefs = p;
    final f = _prefsFile;
    if (f != null) unawaited(AppStorage.writeJson(f, p.toJson()).catchError((_) {}));
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), flush);
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    final f = _historyFile;
    if (f == null) return;
    try {
      await AppStorage.writeJson(f, [for (final e in history) e.toJson()]);
    } catch (_) {}
  }
}
