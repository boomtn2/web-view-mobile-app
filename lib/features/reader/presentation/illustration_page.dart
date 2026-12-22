import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/lazy_list.dart';
import '../../../l10n/l10n.dart';
import '../../translate/data/translator.dart';
import '../data/illustration.dart';

Future<void> showIllustrationSettings(BuildContext context) async {
  final l = context.l10n;
  IllustrationConfig current;
  try {
    current = await IllustrationConfig.load();
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.miraiStorage)));
    return;
  }
  if (!context.mounted) return;
  var endpoint = current.endpoint, model = current.model, key = '';
  String? error;
  bool saving = false;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) {
        Future<void> save({bool remove = false}) async {
          if (saving) return;
          update(() => saving = true);
          try {
            if (remove) {
              await IllustrationConfig.clear();
            } else {
              final reuse = endpoint == current.endpoint && key.isEmpty;
              await IllustrationConfig(endpoint: endpoint, model: model, key: reuse ? current.key : key).save();
            }
            if (c.mounted) Navigator.pop(c);
          } catch (e) {
            if (c.mounted) {
              update(() {
                saving = false;
                error = e is TranslateException ? e.message : l.miraiStorage;
              });
            }
          }
        }

        return AlertDialog(
          scrollable: true,
          title: Text(l.artSettings),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.artApiHint),
              TextFormField(
                initialValue: endpoint,
                keyboardType: TextInputType.url,
                autocorrect: false,
                onChanged: (v) => endpoint = v.trim(),
                decoration: const InputDecoration(labelText: 'URL'),
              ),
              TextFormField(
                initialValue: model,
                autocorrect: false,
                onChanged: (v) => model = v.trim(),
                decoration: const InputDecoration(labelText: 'Model'),
              ),
              TextField(
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                onChanged: (v) => key = v.trim(),
                decoration: InputDecoration(labelText: 'API key', hintText: current.key.isEmpty ? null : l.miraiSaved),
              ),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
            ],
          ),
          actions: [
            if (current.key.isNotEmpty)
              IconButton(
                tooltip: l.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: saving ? null : () => save(remove: true),
              ),
            TextButton(onPressed: saving ? null : () => Navigator.pop(c), child: Text(l.cancel)),
            FilledButton(onPressed: saving ? null : save, child: Text(l.save)),
          ],
        );
      },
    ),
  );
}

class IllustrationPage extends StatefulWidget {
  const IllustrationPage({super.key, required this.url, required this.title, required this.passage});
  final String url, title, passage;
  @override
  State<IllustrationPage> createState() => _IllustrationPageState();
}

class _IllustrationPageState extends State<IllustrationPage> {
  late final art = ChapterArt(widget.url);
  late final text = TextEditingController(text: widget.passage);
  Uint8List? image;
  bool busy = false, loading = true;
  String? error;
  int style = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      image = await art.read();
    } catch (_) {
      error = tr.artFailed;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    art.cancel();
    text.dispose();
    super.dispose();
  }

  Future<void> generate() async {
    if (busy || text.text.trim().isEmpty) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final config = await IllustrationConfig.load();
      if (!mounted) return;
      if (config.key.isEmpty) {
        await showIllustrationSettings(context);
        return;
      }
      final result = await art.generate(
        config,
        text.text.trim(),
        ['watercolor', 'hand-drawn color manga', 'cinematic digital painting'][style],
      );
      if (mounted) setState(() => image = result);
    } catch (e) {
      if (mounted) error = e is TranslateException ? e.message : tr.artFailed;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final styles = [l.artWatercolor, l.artManga, l.artDigital];
    return Scaffold(
      appBar: AppBar(
        title: Text(l.artTitle),
        actions: [
          IconButton(
            tooltip: l.artSettings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: busy ? null : () => showIllustrationSettings(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: loading
                ? const CircularProgressIndicator()
                : lazyList(
                    padding: const EdgeInsets.all(18),
                    rows: [
                      (context) => Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
                      (context) => const SizedBox(height: 12),
                      if (image != null)
                        (context) => AspectRatio(
                          aspectRatio: 1,
                          child: InteractiveViewer(maxScale: 5, child: Image.memory(image!, fit: BoxFit.contain)),
                        ),
                      if (busy) (_) => const LinearProgressIndicator(),
                      if (error != null)
                        (context) => Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      (context) => const SizedBox(height: 16),
                      (context) => TextField(
                        controller: text,
                        enabled: !busy,
                        minLines: 4,
                        maxLines: 8,
                        maxLength: 1800,
                        decoration: InputDecoration(labelText: l.artScene, border: const OutlineInputBorder()),
                      ),
                      (context) => Wrap(
                        spacing: 8,
                        children: [
                          for (int i = 0; i < styles.length; i++)
                            ChoiceChip(
                              label: Text(styles[i]),
                              selected: style == i,
                              onSelected: busy ? null : (_) => setState(() => style = i),
                            ),
                        ],
                      ),
                      (context) => const SizedBox(height: 12),
                      (context) => Text(l.artHint, style: Theme.of(context).textTheme.bodySmall),
                      (context) => const SizedBox(height: 12),
                      (context) => FilledButton.icon(
                        onPressed: busy ? null : generate,
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(image == null ? l.artGenerate : l.artReplace),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
