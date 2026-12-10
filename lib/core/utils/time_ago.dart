/// "5 phút trước", "hôm qua"…
String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return '';
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'vừa xong';
  if (d.inHours < 1) return '${d.inMinutes} phút trước';
  if (d.inDays < 1) return '${d.inHours} giờ trước';
  if (d.inDays == 1) return 'hôm qua';
  if (d.inDays < 30) return '${d.inDays} ngày trước';
  return '${t.day}/${t.month}/${t.year}';
}
