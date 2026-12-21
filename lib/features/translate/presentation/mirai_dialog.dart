import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../data/mirai_translator.dart';
import '../data/translator.dart';

Future<bool?> showMiraiDialog(BuildContext context) async {
  await MiraiTranslator.load();
  if (!context.mounted) return null;
  return showDialog<bool>(context: context, builder: (_) => const _MiraiDialog(), barrierDismissible: false);
}

class _MiraiDialog extends StatefulWidget {
  const _MiraiDialog();
  @override
  State<_MiraiDialog> createState() => _MiraiDialogState();
}

class _MiraiDialogState extends State<_MiraiDialog> {
  final keyField = TextEditingController();
  final model = TextEditingController(text: MiraiTranslator.current.model);
  final vision = TextEditingController(text: MiraiTranslator.current.visionModel);
  List<String> models = const [];
  bool busy = false;
  String? error;
  MiraiTranslator get config => MiraiTranslator(
    keyField.text.trim().isEmpty ? MiraiTranslator.current.key : keyField.text.trim(),
    model.text.trim(),
    visionModel: vision.text.trim(),
  );

  @override
  void dispose() {
    keyField.dispose();
    model.dispose();
    vision.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on TranslateException catch (e) {
      error = e.message;
    } catch (_) {
      error = tr.miraiStorage;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget modelField(TextEditingController controller, String label) => TextField(
    controller: controller,
    enabled: !busy,
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: models.isEmpty
          ? null
          : PopupMenuButton<String>(
              enabled: !busy,
              icon: const Icon(Icons.arrow_drop_down),
              onSelected: (value) => controller.text = value,
              itemBuilder: (_) => [for (final id in models) PopupMenuItem(value: id, child: Text(id))],
            ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final stored = MiraiTranslator.current.key.isNotEmpty;
    return AlertDialog(
      title: Text(l.miraiSettings),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(MiraiTranslator.endpoint),
            TextField(
              controller: keyField,
              enabled: !busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: 'API key', hintText: stored ? l.miraiSaved : null),
            ),
            TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(l.miraiModels),
              onPressed: busy
                  ? null
                  : () => run(() async {
                      models = await config.models();
                      if (context.mounted) FocusScope.of(context).unfocus();
                    }),
            ),
            modelField(model, l.miraiModel),
            modelField(vision, l.miraiVision),
            const SizedBox(height: 12),
            Text(l.engineMiraiDesc, style: Theme.of(context).textTheme.bodySmall),
            if (busy) const LinearProgressIndicator(),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        if (stored)
          IconButton(
            tooltip: l.miraiRemove,
            icon: const Icon(Icons.delete_outline),
            onPressed: busy
                ? null
                : () => run(() async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text(l.miraiRemove),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l.delete)),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    await MiraiTranslator.clear();
                    if (context.mounted) Navigator.pop(context, false);
                  }),
          ),
        TextButton(onPressed: busy ? null : () => Navigator.pop(context, false), child: Text(l.cancel)),
        FilledButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  await config.save();
                  if (context.mounted) Navigator.pop(context, true);
                }),
          child: Text(l.save),
        ),
      ],
    );
  }
}
