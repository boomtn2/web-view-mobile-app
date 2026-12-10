import '../../l10n/l10n.dart';

/// "5 phút trước", "hôm qua"…
String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return '';
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return tr.timeJustNow;
  if (d.inHours < 1) return tr.timeMinutesAgo(d.inMinutes);
  if (d.inDays < 1) return tr.timeHoursAgo(d.inHours);
  if (d.inDays == 1) return tr.timeYesterday;
  if (d.inDays < 30) return tr.timeDaysAgo(d.inDays);
  return '${t.day}/${t.month}/${t.year}';
}
