/// Chuẩn hoá văn bản tiếng Việt trước khi đọc bằng giọng chạy trên máy (Piper / ViFastTts):
/// đổi số, ngày giờ, tiền, đơn vị, viết tắt và từ tiếng Anh thông dụng thành chữ đọc được.
///
/// Máy đọc Piper phiên âm bằng espeak-ng tiếng Việt, nên chữ số và từ tiếng Anh đọc theo
/// luật tiếng Việt rất sai ("download" → "đ-ô-u-n-lô-a-đ"). Bước này chạy trước khi phiên âm.
///
/// Quy tắc dựa theo frontend của ViFastTts (MIT / Apache-2.0), sửa thêm các chỗ nó đọc sai:
/// ngày không có năm (`25/12`), `12h30p`, số thứ tự (`thứ 4`), số dính chữ (`12a`, `v2`),
/// dấu phẩy tách nghìn kiểu Anh (`1,234,567`). Từ điển: `vi_lexicon.dart`.
library;

part 'vi_lexicon.dart';

const _digitWords = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];

// ---------------------------------------------------------------------------
// Đọc số (giọng Bắc: nghìn, linh, tư)

String _under100(int n) {
  if (n < 10) return _digitWords[n];
  final q = n ~/ 10, r = n % 10;
  final head = q == 1 ? 'mười' : '${_digitWords[q]} mươi';
  if (r == 0) return head;
  final tail = switch (r) {
    1 when q > 1 => 'mốt',
    4 when q > 1 => 'tư',
    5 => 'lăm',
    _ => _digitWords[r],
  };
  return '$head $tail';
}

/// [full]: nhóm không đứng đầu, đọc đủ hàng trăm ("không trăm linh năm").
String _under1000(int n, {bool full = false}) {
  if (!full && n < 100) return _under100(n);
  final q = n ~/ 100, r = n % 100;
  final head = '${_digitWords[q]} trăm';
  if (r == 0) return head;
  if (r < 10) return '$head linh ${_digitWords[r]}';
  return '$head ${_under100(r)}';
}

String _belowBillion(int n, {required bool started}) {
  final groups = [n ~/ 1000000, (n ~/ 1000) % 1000, n % 1000];
  const scales = ['triệu', 'nghìn', ''];
  final parts = <String>[];
  for (var i = 0; i < 3; i++) {
    final g = groups[i];
    if (g == 0) continue;
    parts.add('${_under1000(g, full: started)} ${scales[i]}'.trim());
    started = true;
  }
  return parts.join(' ');
}

/// Đọc số nguyên: 1005000 → "một triệu không trăm linh năm nghìn".
String readVietnameseNumber(int n) {
  if (n < 0) return 'âm ${readVietnameseNumber(-n)}';
  if (n == 0) return _digitWords[0];
  const billion = 1000000000;
  if (n >= billion) {
    final rest = n % billion;
    final head = '${readVietnameseNumber(n ~/ billion)} tỷ';
    return rest == 0 ? head : '$head ${_belowBillion(rest, started: true)}';
  }
  return _belowBillion(n, started: false);
}

/// Đọc từng chữ số: "007" → "không không bảy".
String _readDigits(String digits) => [
  for (final c in digits.codeUnits)
    if (c >= 0x30 && c <= 0x39) _digitWords[c - 0x30],
].join(' ');

/// Đọc dãy chữ số không dấu phân cách: số dài hoặc có số 0 đứng đầu thì đọc từng chữ số.
String _readInteger(String digits) {
  if (digits.length > 1 && digits.startsWith('0') || digits.length > 15) return _readDigits(digits);
  return readVietnameseNumber(int.parse(digits));
}

String _readDecimal(String whole, String frac) {
  final f = frac.length <= 2 && !frac.startsWith('0') ? _readInteger(frac) : _readDigits(frac);
  return '${_readInteger(whole)} phẩy $f';
}

final _numeral = RegExp(r'\d+(?:[.,]\d+)*');

/// Đọc một số có dấu phân cách. Kiểu Việt: chấm tách nghìn, phẩy thập phân
/// (`1.234.567,5`); nhận cả kiểu Anh khi không thể hiểu khác (`1,234,567`, `1,234.5`).
String readVietnameseNumeral(String lit) {
  final parts = lit.split(RegExp(r'[.,]'));
  if (parts.length == 1) return _readInteger(lit);
  final seps = [
    for (final c in lit.split(''))
      if (c == '.' || c == ',') c,
  ];
  final groupsOf3 = parts.skip(1).every((p) => p.length == 3) && parts.first.length <= 3;
  if (seps.toSet().length == 2) {
    // Cả chấm và phẩy: dấu cuối là dấu thập phân, dấu kia tách nghìn.
    final last = lit.lastIndexOf(seps.last);
    final whole = lit.substring(0, last).replaceAll(RegExp(r'[.,]'), '');
    return _readDecimal(whole, lit.substring(last + 1));
  }
  final sep = seps.first;
  if (seps.length > 1) {
    if (groupsOf3) return _readInteger(parts.join());
    // Số phiên bản / địa chỉ IP: 192.168.1.1
    return parts.map(_readInteger).join(sep == '.' ? ' chấm ' : ', ');
  }
  if (sep == '.' && parts[1].length == 3 && parts[0].length <= 3) return _readInteger(parts.join());
  return _readDecimal(parts[0], parts[1]);
}

// ---------------------------------------------------------------------------
// Âm tiết tiếng Việt (để không đổi nhầm "to", "an", "ban"... thành từ tiếng Anh)

const _toneless = {
  'à': 'a',
  'á': 'a',
  'ả': 'a',
  'ã': 'a',
  'ạ': 'a',
  'ằ': 'ă',
  'ắ': 'ă',
  'ẳ': 'ă',
  'ẵ': 'ă',
  'ặ': 'ă',
  'ầ': 'â',
  'ấ': 'â',
  'ẩ': 'â',
  'ẫ': 'â',
  'ậ': 'â',
  'è': 'e',
  'é': 'e',
  'ẻ': 'e',
  'ẽ': 'e',
  'ẹ': 'e',
  'ề': 'ê',
  'ế': 'ê',
  'ể': 'ê',
  'ễ': 'ê',
  'ệ': 'ê',
  'ì': 'i',
  'í': 'i',
  'ỉ': 'i',
  'ĩ': 'i',
  'ị': 'i',
  'ò': 'o',
  'ó': 'o',
  'ỏ': 'o',
  'õ': 'o',
  'ọ': 'o',
  'ồ': 'ô',
  'ố': 'ô',
  'ổ': 'ô',
  'ỗ': 'ô',
  'ộ': 'ô',
  'ờ': 'ơ',
  'ớ': 'ơ',
  'ở': 'ơ',
  'ỡ': 'ơ',
  'ợ': 'ơ',
  'ù': 'u',
  'ú': 'u',
  'ủ': 'u',
  'ũ': 'u',
  'ụ': 'u',
  'ừ': 'ư',
  'ứ': 'ư',
  'ử': 'ư',
  'ữ': 'ư',
  'ự': 'ư',
  'ỳ': 'y',
  'ý': 'y',
  'ỷ': 'y',
  'ỹ': 'y',
  'ỵ': 'y',
};

const _vowelGroups = [
  'iêu',
  'yêu',
  'uôi',
  'ươi',
  'ươu',
  'oai',
  'oay',
  'oao',
  'oeo',
  'uây',
  'uya',
  'uyê',
  'uyu',
  'oa',
  'oă',
  'oe',
  'uâ',
  'uê',
  'uy',
  'uơ',
  'ia',
  'iê',
  'yê',
  'ua',
  'uô',
  'ưa',
  'ươ',
  'ai',
  'ao',
  'au',
  'ay',
  'âu',
  'ây',
  'eo',
  'êu',
  'iu',
  'oi',
  'ôi',
  'ơi',
  'ui',
  'ưi',
  'ưu',
  'oo',
  'a',
  'ă',
  'â',
  'e',
  'ê',
  'i',
  'o',
  'ô',
  'ơ',
  'u',
  'ư',
  'y',
];

final _syllable = RegExp(
  '^(?:ngh|ng|gh|gi|kh|nh|ph|qu|th|tr|ch|[bcdđghklmnprstvx])?'
  '(?:${_vowelGroups.join('|')})'
  r'(?:ch|nh|ng|[cmnpt])?$',
);

/// [word] (chữ thường) có thể là một âm tiết tiếng Việt không.
bool isVietnameseSyllable(String word) {
  final base = word.split('').map((c) => _toneless[c] ?? c).join();
  return _syllable.hasMatch(base) || base == 'gi';
}

// ---------------------------------------------------------------------------
// Từ, viết tắt, chữ cái

final _upper = RegExp(r'^[A-Z]+$');

String _spell(String letters) => [for (final c in letters.toLowerCase().split('')) _viLetters[c] ?? c].join(' ');

/// Cách đọc một từ (chỉ gồm chữ cái). [allCaps]: cả câu viết hoa (tiêu đề), không coi
/// từ viết hoa là viết tắt. [spellShort]: từ lạ ngắn thì đánh vần (dùng cho từ dính số).
String _readWord(String token, {required bool allCaps, bool spellShort = false}) {
  if (!allCaps) {
    final exact = _viAcronyms[token] ?? _viProducts[token];
    if (exact != null) return exact;
  }
  final lower = token.toLowerCase();
  if (isVietnameseSyllable(lower)) return token;
  final known = _viWords[lower];
  if (known != null) return known;
  if (!_upper.hasMatch(token) && !RegExp(r'^[a-z]+$').hasMatch(token)) return token; // chữ có dấu lạ
  if (token.length == 1 || spellShort && token.length <= 4 || !allCaps && token.length <= 4 && _upper.hasMatch(token)) {
    return _spell(token);
  }
  return token;
}

// ---------------------------------------------------------------------------
// Ngày giờ, đơn vị

String _month(int m) => m == 4 ? 'tư' : readVietnameseNumber(m);

String _date(int d, int m, [int? y, bool sayDay = true]) {
  final s = '${sayDay ? 'ngày ' : ''}${readVietnameseNumber(d)} tháng ${_month(m)}';
  return y == null ? s : '$s năm ${readVietnameseNumber(y)}';
}

bool _validDate(int d, int m) => d >= 1 && d <= 31 && m >= 1 && m <= 12;

String? _clock(int h, int m, [int? s]) {
  if (h > 24 || m > 59 || (s != null && s > 59)) return null;
  final hh = '${readVietnameseNumber(h)} giờ';
  final mm = m == 0 ? '' : ' ${m < 10 ? 'linh ' : ''}${readVietnameseNumber(m)} phút';
  final ss = s == null || s == 0 ? '' : ' ${readVietnameseNumber(s)} giây';
  return '$hh$mm$ss';
}

/// Đơn vị / tiền tệ đứng ngay sau số. Khoá dài đặt trước để regex khớp dài nhất.
const _units = {
  'km/h': 'ki lô mét trên giờ',
  'm/s': 'mét trên giây',
  'km²': 'ki lô mét vuông',
  'km2': 'ki lô mét vuông',
  'm²': 'mét vuông',
  'm2': 'mét vuông',
  'm³': 'mét khối',
  'm3': 'mét khối',
  'cm²': 'xen ti mét vuông',
  'cm2': 'xen ti mét vuông',
  '°C': 'độ xê',
  '°F': 'độ ép',
  'mAh': 'mi li am pe giờ',
  'kWh': 'ki lô oát giờ',
  'GHz': 'ghi ga héc',
  'MHz': 'mê ga héc',
  'kHz': 'ki lô héc',
  'Hz': 'héc',
  'TB': 'tê ra bai',
  'GB': 'ghi ga bai',
  'MB': 'mê ga bai',
  'KB': 'ki lô bai',
  'kB': 'ki lô bai',
  'km': 'ki lô mét',
  'cm': 'xen ti mét',
  'mm': 'mi li mét',
  'kg': 'ki lô gam',
  'mg': 'mi li gam',
  'ml': 'mi li lít',
  'ha': 'héc ta',
  'kW': 'ki lô oát',
  'tấn': 'tấn',
  'VNĐ': 'đồng',
  'VND': 'đồng',
  'vnđ': 'đồng',
  'vnd': 'đồng',
  'đồng': 'đồng',
  'đ': 'đồng',
  'USD': 'đô la',
  'usd': 'đô la',
  r'$': 'đô la',
  '€': 'ơ rô',
  'EUR': 'ơ rô',
  'triệu': 'triệu',
  'tr': 'triệu',
  'tỷ': 'tỷ',
  'tỉ': 'tỷ',
  'k': 'nghìn',
  'K': 'nghìn',
  '%': 'phần trăm',
  'm': 'mét',
  'g': 'gam',
  'l': 'lít',
  'W': 'oát',
  'V': 'vôn',
  'h': 'giờ',
  'p': 'phút',
  'ph': 'phút',
  's': 'giây',
};

/// Đơn vị một chữ cái dễ trùng chữ thường: chỉ nhận khi viết liền sau số ("5m", "30p").
const _attachedOnly = {'m', 'g', 'l', 'h', 'p', 'ph', 's', 'k', 'K', 'W', 'V', 'tr'};

final _unitRe = RegExp(
  r'(?<![\p{L}\p{N}_.,])(\d+(?:[.,]\d+)*)(\s*)('
  '${(_units.keys.toList()..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|')}'
  r')(?![\p{L}\p{N}_])',
  unicode: true,
);

// ---------------------------------------------------------------------------

String _rx(String text, RegExp re, String? Function(Match m) f) => text.replaceAllMapped(re, (m) => f(m) ?? m[0]!);

int _n(Match m, int g) => int.parse(m[g]!);

final _phraseRe = RegExp(
  '(?<![\\p{L}\\p{N}_])(?:${(_viPhrases.keys.toList()..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}_])',
  caseSensitive: false,
  unicode: true,
);
final _phraseLower = {for (final e in _viPhrases.entries) e.key.toLowerCase(): e.value};

final _lowercase = RegExp(r'\p{Ll}', unicode: true);
final _hourRe = RegExp(r'(?<![\p{L}\p{N}_])(\d{1,2})h(\d{1,2})?(?:ph|p|\x27)?(?![\p{L}\p{N}_])', unicode: true);
final _timeRe = RegExp(r'(?<![\d:])(\d{1,2}):(\d{2})(?::(\d{2}))?(?![\d:])');
final _fullDateRe = RegExp(r'(?<![\d/.\-])(?:([Nn]gày)\s+)?(\d{1,2})([/.\-])(\d{1,2})\3(\d{4})(?![\d/.\-])');
final _monthYearRe = RegExp(r'(?<![\d/])(?:([Tt]háng)\s+)?(\d{1,2})/(\d{4})(?![\d/])');
final _dayMonthRe = RegExp(
  r'(?<![\d/])(?:((?:[Nn]gày|[Hh]ôm|[Ss]áng|[Tt]rưa|[Cc]hiều|[Tt]ối|[Đđ]êm|[Tt]ừ|[Đđ]ến|[Tt]ới|[Mm]ùng)\s+))?(\d{1,2})/(\d{1,2})(?![\d/])',
);
final _phoneRe = RegExp(r'(?<![\p{N}+])(?:\+84|0)\d{2,3}[\s.\-]?\d{3}[\s.\-]?\d{3,4}(?![\p{N}])', unicode: true);
final _scoreRe = RegExp(r'([Tt]ỉ số|[Tt]ỷ số)\s+(\d+)\s*[-–:]\s*(\d+)');
final _rangeRe = RegExp(r'(?<![\p{L}\p{N}_.,\-])(\d+(?:[.,]\d+)*)\s*[-–—]\s*(?=\d)', unicode: true);
final _negativeRe = RegExp(r'(?<=^|[\s(])[-−–](?=\d)');
final _ordinalRe = RegExp(r'(?<![\p{L}])([Tt]hứ)\s+(\d+)(?![\p{N}])', unicode: true);
final _romanRe = RegExp(
  r'(?<![\p{L}])((?:[Cc]hương|[Pp]hần|[Qq]uyển|[Tt]ập|[Hh]ồi|[Kk]hoá|[Kk]hóa|[Kk]ỳ|[Kk]ì|[Tt]hế kỷ|[Tt]hế kỉ|[Tt]hứ)\s+)([IVXLCDM]+)(?![\p{L}\p{N}])',
  unicode: true,
);
final _alnumRe = RegExp(
  r'(?<![\p{L}\p{N}_])(?=[\p{L}\d]*\d)(?=[\p{L}\d]*\p{L})[\p{L}\d]+(?![\p{L}\p{N}_])',
  unicode: true,
);
final _runRe = RegExp(r'\d+|\p{L}+', unicode: true);
final _numeralRe = RegExp(r'(?<![\p{N}])\d+(?:[.,]\d+)*(?![\p{N}])', unicode: true);
final _wordRe = RegExp(r'\p{L}+', unicode: true);

int? _roman(String s) {
  const v = {'I': 1, 'V': 5, 'X': 10, 'L': 50, 'C': 100, 'D': 500, 'M': 1000};
  var total = 0;
  for (var i = 0; i < s.length; i++) {
    final cur = v[s[i]]!, next = i + 1 < s.length ? v[s[i + 1]]! : 0;
    total += cur < next ? -cur : cur;
  }
  // Chỉ nhận dạng chuẩn (IV, không phải IIII).
  return total > 0 && total < 4000 && _toRoman(total) == s ? total : null;
}

String _toRoman(int n) {
  const vals = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const syms = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
  final b = StringBuffer();
  for (var i = 0; i < vals.length; i++) {
    while (n >= vals[i]) {
      b.write(syms[i]);
      n -= vals[i];
    }
  }
  return '$b';
}

String _ordinal(int n) => switch (n) {
  1 => 'nhất',
  4 => 'tư',
  _ => readVietnameseNumber(n),
};

/// Chuẩn hoá [text] để máy đọc tiếng Việt đọc đúng.
String normalizeVietnamese(String text) {
  if (text.isEmpty) return text;
  final allCaps = !_lowercase.hasMatch(text);
  var t = text;

  // Cụm cố định (TP.HCM, v.v.) trước khi tách từ.
  t = _rx(t, _phraseRe, (m) => _phraseLower[m[0]!.toLowerCase()]);

  // Giờ: 14:30, 14h30, 14h30p, 18h.
  t = _rx(t, _timeRe, (m) => _clock(_n(m, 1), _n(m, 2), m[3] == null ? null : _n(m, 3)));
  t = _rx(t, _hourRe, (m) => _clock(_n(m, 1), m[2] == null ? 0 : _n(m, 2)));

  // Ngày: 25/12/2023, 12/2023, 25/12 (khi có "ngày"/"hôm"... hoặc ngày > 12 nên không thể là phân số).
  t = _rx(t, _fullDateRe, (m) {
    final d = _n(m, 2), mo = _n(m, 4);
    return _validDate(d, mo) ? _date(d, mo, _n(m, 5)) : null;
  });
  t = _rx(t, _monthYearRe, (m) {
    final mo = _n(m, 2);
    if (mo < 1 || mo > 12) return null;
    return 'tháng ${_month(mo)} năm ${readVietnameseNumber(_n(m, 3))}';
  });
  t = _rx(t, _dayMonthRe, (m) {
    final d = _n(m, 2), mo = _n(m, 3);
    final keyword = m[1];
    if (!_validDate(d, mo) || (keyword == null && d <= 12)) return null;
    final kw = keyword?.trim().toLowerCase();
    // "ngày 25/12" → "ngày hai mươi lăm…"; "hôm 25/12", "mùng 5/1" → giữ từ khoá, không thêm "ngày".
    if (kw == null || kw == 'ngày') return _date(d, mo);
    return '$keyword${_date(d, mo, null, kw != 'hôm' && kw != 'mùng')}';
  });

  // Số điện thoại: đọc từng chữ số.
  t = _rx(t, _phoneRe, (m) {
    final digits = m[0]!.replaceAll(RegExp(r'\D'), '');
    return _readDigits(digits.startsWith('84') ? '0${digits.substring(2)}' : digits);
  });

  // Tỉ số 2-1 → "hai một"; khoảng 3-5 → "ba đến năm"; số âm.
  t = _rx(t, _scoreRe, (m) => '${m[1]} ${readVietnameseNumber(_n(m, 2))} ${readVietnameseNumber(_n(m, 3))}');
  t = _rx(t, _rangeRe, (m) => '${m[1]} đến ');
  t = t.replaceAll(_negativeRe, 'âm ');

  // Phép tính giữa hai số.
  t = t
      .replaceAll(RegExp(r'(?<=\d)\s*[x×]\s*(?=\d)'), ' nhân ')
      .replaceAll(RegExp(r'(?<=\d)\s*\+\s*(?=\d)'), ' cộng ')
      .replaceAll(RegExp(r'(?<=\d)\s*÷\s*(?=\d)'), ' chia ')
      .replaceAll(RegExp(r'(?<=\d)\s*=\s*(?=\d)'), ' bằng ');

  // Phân số a/b (sau khi đã lấy ngày tháng).
  t = _rx(t, RegExp(r'(?<![\d/.,])(\d+)\s*/\s*(\d+)(?![\d/])'), (m) {
    return '${_readInteger(m[1]!)} phần ${_readInteger(m[2]!)}';
  });

  // Số thứ tự, số La Mã sau "chương", "thế kỷ"...
  t = _rx(t, _ordinalRe, (m) => '${m[1]} ${_ordinal(_n(m, 2))}');
  t = _rx(t, _romanRe, (m) {
    final n = _roman(m[2]!);
    if (n == null) return null;
    final kw = m[1]!;
    return '$kw${kw.trim().toLowerCase() == 'thứ' ? _ordinal(n) : readVietnameseNumber(n)}';
  });

  // Tiền tệ đứng trước ($5) và đơn vị đứng sau (5km, 50k, 25.000đ, 12,5%).
  t = _rx(t, RegExp(r'([$€])\s*(\d+(?:[.,]\d+)*)'), (m) => '${readVietnameseNumeral(m[2]!)} ${_units[m[1]]}');
  t = _rx(t, _unitRe, (m) {
    final unit = m[3]!;
    if (m[2]!.isNotEmpty && _attachedOnly.contains(unit)) return null;
    return '${readVietnameseNumeral(m[1]!)} ${_units[unit]}';
  });

  // Từ dính số: 12a, v2, RTX3080, 4G.
  t = _rx(t, _alnumRe, (m) {
    final tok = m[0]!;
    final whole = _viAcronyms[tok] ?? _viProducts[tok] ?? _viWords[tok.toLowerCase()];
    if (whole != null) return whole;
    return _runRe
        .allMatches(tok)
        .map((r) {
          final s = r[0]!;
          return _numeral.hasMatch(s) && s.codeUnitAt(0) <= 0x39
              ? _readInteger(s)
              : _readWord(s, allCaps: allCaps, spellShort: true);
        })
        .join(' ');
  });

  // Số còn lại.
  t = _rx(t, _numeralRe, (m) => readVietnameseNumeral(m[0]!));

  // Từ tiếng Anh, viết tắt.
  t = _rx(t, _wordRe, (m) => _readWord(m[0]!, allCaps: allCaps));
  t = t.replaceAll(RegExp(r'(?<=\p{L})\s*&\s*(?=\p{L})', unicode: true), ' và ');

  return t.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
}
