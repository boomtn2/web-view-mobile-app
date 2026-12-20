import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Hộp xác nhận; trả về true nếu người dùng bấm [action].
Future<bool> confirm(BuildContext context, {required String title, String? message, String? action}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action ?? context.l10n.delete)),
      ],
    ),
  );
  return ok ?? false;
}

/// Hộp nhập một dòng chữ; trả về null nếu huỷ hoặc để trống.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String? hint,
  String initial = '',
  int maxLines = 1,
}) async {
  var value = initial;
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        onChanged: (text) => value = text,
        autofocus: true,
        maxLines: maxLines,
        minLines: maxLines > 1 ? 4 : 1,
        keyboardType: maxLines == 1 ? TextInputType.url : TextInputType.multiline,
        decoration: InputDecoration(hintText: hint, border: maxLines > 1 ? const OutlineInputBorder() : null),
        onFieldSubmitted: maxLines == 1 ? (v) => Navigator.pop(c, v) : null,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(context.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, value), child: Text(context.l10n.ok)),
      ],
    ),
  );
  final v = result?.trim();
  return v == null || v.isEmpty ? null : v;
}
