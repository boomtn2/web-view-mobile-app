import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../data/codex_host_translator.dart';
import '../data/translator.dart';

/// Hộp thoại nhập địa chỉ + token Codex Host. Trả về `true` khi đã lưu.
Future<bool?> showCodexHostDialog(BuildContext context) async {
  await context.read<CodexHostTranslator>().load();
  if (!context.mounted) return null;
  return showDialog<bool>(context: context, builder: (_) => const _CodexHostDialog());
}

class _CodexHostDialog extends StatefulWidget {
  const _CodexHostDialog();

  @override
  State<_CodexHostDialog> createState() => _CodexHostDialogState();
}

class _CodexHostDialogState extends State<_CodexHostDialog> {
  late final CodexHostTranslator _host = context.read<CodexHostTranslator>();
  late final _url = TextEditingController(text: _host.config.value.url);
  late final _token = TextEditingController(text: _host.config.value.token);
  bool _testing = false;
  bool _hideToken = true;
  String? _result;
  bool _ok = false;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  CodexHostConfig get _value => CodexHostConfig.fromInput(_url.text, _token.text);

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    String message;
    var ok = false;
    try {
      message = await _host.testConnection(_value);
      ok = true;
    } on TranslateException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() {
      _testing = false;
      _result = message;
      _ok = ok;
    });
  }

  Future<void> _save() async {
    await _host.save(_value);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Codex Host'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: context.l10n.address,
                hintText: 'https://xxx.trycloudflare.com',
                helperText: context.l10n.codexAddressHelper,
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _token,
              autocorrect: false,
              obscureText: _hideToken,
              decoration: InputDecoration(
                labelText: context.l10n.tokenOptional,
                helperText: context.l10n.tokenHelper,
                suffixIcon: IconButton(
                  tooltip: _hideToken ? context.l10n.showToken : context.l10n.hideToken,
                  icon: Icon(_hideToken ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hideToken = !_hideToken),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_testing)
              Row(
                children: [
                  const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Text(context.l10n.checking),
                ],
              )
            else if (_result != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _ok ? Icons.check_circle : Icons.error_outline,
                    size: 18,
                    color: _ok ? Colors.green.shade700 : theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _result!,
                      style: TextStyle(color: _ok ? Colors.green.shade800 : theme.colorScheme.error),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _testing ? null : _test, child: Text(context.l10n.test)),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(onPressed: _save, child: Text(context.l10n.save)),
      ],
    );
  }
}
