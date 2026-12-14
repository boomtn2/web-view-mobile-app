import 'dart:convert';
import 'dart:typed_data';

/// Bộ tách từ SentencePiece BPE viết bằng Dart, đủ cho model Marian (HachimiMT):
/// đọc file `.spm`, chuẩn hoá bằng bảng `precompiled_charsmap` (nmt_nfkc), ghép BPE
/// theo điểm, tách ký tự lạ thành byte (`<0xE4>`), và ghép ngược khi giải mã.
///
/// Làm theo `normalizer.cc` và `bpe_model.cc` của SentencePiece để ra đúng các mảnh
/// như thư viện gốc (đối chiếu trong test/offline_translate_test.dart).
class SpmTokenizer {
  SpmTokenizer._(this._pieces, this._charsMap, this._addDummyPrefix, this._removeExtraSpaces, this._byteFallback);

  /// Đọc model từ nội dung file `.spm`.
  factory SpmTokenizer.fromBytes(Uint8List bytes) {
    final pieces = <String, double>{};
    Uint8List? charsMap;
    var addDummyPrefix = true, removeExtra = true, byteFallback = false;
    for (final f in _Proto(bytes).fields()) {
      switch (f.number) {
        case 1: // SentencePiece
          String? piece;
          var score = 0.0;
          var type = 1;
          for (final g in _Proto(f.bytes!).fields()) {
            if (g.number == 1) piece = utf8.decode(g.bytes!);
            if (g.number == 2) score = g.float!;
            if (g.number == 3) type = g.varint!;
          }
          // Chỉ mảnh thường / do người dùng định nghĩa được dùng để ghép BPE.
          if (piece != null && (type == 1 || type == 4)) pieces[piece] = score;
        case 2: // TrainerSpec
          for (final g in _Proto(f.bytes!).fields()) {
            if (g.number == 35) byteFallback = g.varint != 0;
          }
        case 3: // NormalizerSpec
          for (final g in _Proto(f.bytes!).fields()) {
            if (g.number == 2) charsMap = g.bytes;
            if (g.number == 3) addDummyPrefix = g.varint != 0;
            if (g.number == 4) removeExtra = g.varint != 0;
          }
      }
    }
    return SpmTokenizer._(
      pieces,
      charsMap == null || charsMap.isEmpty ? null : _CharsMap(charsMap),
      addDummyPrefix,
      removeExtra,
      byteFallback,
    );
  }

  static const space = '▁'; // ▁

  final Map<String, double> _pieces;
  final _CharsMap? _charsMap;
  final bool _addDummyPrefix;
  final bool _removeExtraSpaces;
  final bool _byteFallback;

  /// Chuẩn hoá như SentencePiece: NFKC theo bảng, gộp khoảng trắng, thay ' ' bằng '▁'.
  String normalize(String text) {
    final input = utf8.encode(text);
    final out = BytesBuilder(copy: false);
    final sp = utf8.encode(space);
    var pos = 0;
    // Bỏ khoảng trắng đầu.
    if (_removeExtraSpaces) {
      while (pos < input.length) {
        final (s, n) = _normalizePrefix(input, pos);
        if (s.isEmpty || s.any((b) => b != 0x20)) break;
        pos += n;
      }
    }
    if (pos >= input.length) return '';
    if (_addDummyPrefix) out.add(sp);
    var prevSpace = _removeExtraSpaces;
    while (pos < input.length) {
      final (s0, n) = _normalizePrefix(input, pos);
      var s = s0;
      if (prevSpace) {
        var i = 0;
        while (i < s.length && s[i] == 0x20) {
          i++;
        }
        s = s.sublist(i);
      }
      if (s.isNotEmpty) {
        for (final b in s) {
          if (b == 0x20) {
            out.add(sp);
          } else {
            out.addByte(b);
          }
        }
        prevSpace = s.last == 0x20;
      }
      pos += n;
      if (!_removeExtraSpaces) prevSpace = false;
    }
    var result = utf8.decode(out.takeBytes(), allowMalformed: true);
    if (_removeExtraSpaces) {
      while (result.endsWith(space)) {
        result = result.substring(0, result.length - space.length);
      }
    }
    return result;
  }

  /// Phần đầu của [input] từ [pos] sau khi chuẩn hoá, và số byte đã dùng.
  (List<int>, int) _normalizePrefix(List<int> input, int pos) {
    final map = _charsMap;
    if (map != null) {
      final hit = map.longestPrefix(input, pos);
      if (hit != null) return (hit.$1, hit.$2);
    }
    final n = _utf8Len(input, pos);
    if (n == 0) return (const [0xEF, 0xBF, 0xBD], 1); // byte lỗi → U+FFFD
    return (input.sublist(pos, pos + n), n);
  }

  static int _utf8Len(List<int> b, int pos) {
    final c = b[pos];
    final n = c < 0x80
        ? 1
        : c >= 0xF0 && c < 0xF8
        ? 4
        : c >= 0xE0
        ? 3
        : c >= 0xC0
        ? 2
        : 0;
    if (n == 0 || pos + n > b.length) return 0;
    for (var i = 1; i < n; i++) {
      if (b[pos + i] & 0xC0 != 0x80) return 0;
    }
    return n;
  }

  /// Tách [text] thành các mảnh SentencePiece.
  List<String> encode(String text) {
    final norm = normalize(text);
    if (norm.isEmpty) return const [];
    // Mỗi ký tự Unicode là một mảnh ban đầu.
    final syms = [for (final r in norm.runes) String.fromCharCode(r)];
    // Ghép cặp có điểm cao nhất (bằng điểm thì cặp bên trái trước) cho tới khi hết cặp ghép được.
    while (syms.length > 1) {
      var best = -1;
      var bestScore = double.negativeInfinity;
      for (var i = 0; i + 1 < syms.length; i++) {
        final score = _pieces[syms[i] + syms[i + 1]];
        if (score != null && score > bestScore) {
          bestScore = score;
          best = i;
        }
      }
      if (best < 0) break;
      syms[best] = syms[best] + syms[best + 1];
      syms.removeAt(best + 1);
    }
    final out = <String>[];
    for (final s in syms) {
      if (_pieces.containsKey(s) || !_byteFallback) {
        out.add(s);
      } else {
        for (final b in utf8.encode(s)) {
          out.add('<0x${b.toRadixString(16).toUpperCase().padLeft(2, '0')}>');
        }
      }
    }
    return out;
  }

  static final _byte = RegExp(r'^<0x([0-9A-F]{2})>$');

  /// Ghép các mảnh thành chữ: mảnh byte gộp lại thành UTF-8, '▁' thành khoảng trắng.
  static String decode(Iterable<String> pieces) {
    final out = BytesBuilder(copy: false);
    for (final p in pieces) {
      final m = _byte.firstMatch(p);
      if (m != null) {
        out.addByte(int.parse(m[1]!, radix: 16));
      } else {
        out.add(utf8.encode(p.replaceAll(space, ' ')));
      }
    }
    final s = utf8.decode(out.takeBytes(), allowMalformed: true);
    return s.startsWith(' ') ? s.substring(1) : s;
  }
}

/// Bảng chuẩn hoá của SentencePiece: `[độ dài trie uint32][trie Darts][chuỗi kết quả \0]`.
class _CharsMap {
  _CharsMap(Uint8List blob) {
    final bd = ByteData.sublistView(blob);
    final trieSize = bd.getUint32(0, Endian.little);
    _trie = Uint32List(trieSize ~/ 4);
    for (var i = 0; i < _trie.length; i++) {
      _trie[i] = bd.getUint32(4 + i * 4, Endian.little);
    }
    _normalized = Uint8List.sublistView(blob, 4 + trieSize);
  }

  late final Uint32List _trie;
  late final Uint8List _normalized;

  static bool _hasLeaf(int u) => (u >> 8) & 1 == 1;
  static int _value(int u) => u & 0x7FFFFFFF;
  static int _label(int u) => u & 0x800000FF;
  static int _offset(int u) => (u >> 10) << ((u & 0x200) >> 6);

  /// Tiền tố dài nhất của [input] tại [pos] có trong bảng: (chuỗi thay thế, số byte).
  (List<int>, int)? longestPrefix(List<int> input, int pos) {
    var node = 0;
    var unit = _trie[node];
    node ^= _offset(unit);
    int? bestLen, bestValue;
    for (var i = pos; i < input.length; i++) {
      final c = input[i];
      if (c == 0) break;
      node ^= c;
      if (node >= _trie.length) break;
      unit = _trie[node];
      if (_label(unit) != c) break;
      node ^= _offset(unit);
      if (_hasLeaf(unit)) {
        bestLen = i - pos + 1;
        bestValue = _value(_trie[node]);
      }
    }
    if (bestLen == null) return null;
    var end = bestValue!;
    while (end < _normalized.length && _normalized[end] != 0) {
      end++;
    }
    return (_normalized.sublist(bestValue, end), bestLen);
  }
}

/// Đọc protobuf tối giản (chỉ những kiểu trường file `.spm` dùng).
class _Proto {
  _Proto(this._b);
  final Uint8List _b;

  Iterable<({int number, int? varint, double? float, Uint8List? bytes})> fields() sync* {
    var p = 0;
    int varint() {
      var result = 0, shift = 0;
      while (true) {
        final b = _b[p++];
        result |= (b & 0x7F) << shift;
        if (b < 0x80) return result;
        shift += 7;
      }
    }

    while (p < _b.length) {
      final key = varint();
      final number = key >> 3;
      switch (key & 7) {
        case 0:
          yield (number: number, varint: varint(), float: null, bytes: null);
        case 1:
          p += 8;
        case 2:
          final len = varint();
          yield (number: number, varint: null, float: null, bytes: Uint8List.sublistView(_b, p, p + len));
          p += len;
        case 5:
          final f = ByteData.sublistView(_b, p, p + 4).getFloat32(0, Endian.little);
          p += 4;
          yield (number: number, varint: null, float: f, bytes: null);
        default:
          throw FormatException('protobuf: kiểu trường ${key & 7} không hỗ trợ');
      }
    }
  }
}
