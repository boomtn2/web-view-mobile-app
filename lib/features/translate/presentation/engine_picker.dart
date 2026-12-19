import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../data/translator.dart';
import 'codex_host_dialog.dart';
import 'mirai_dialog.dart';

Future<bool> showEnginePicker(BuildContext context) async {
  final settings = context.read<ReaderSettingsCubit>();
  final current = settings.state.translateEngine;
  final l = context.l10n;
  final picked = await showDialog<TranslateEngine>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.translateEngine),
      children: [
        for (final engine in TranslateEngine.values)
          ListTile(
            leading: Icon(engine == current ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            title: Text(engine.label),
            subtitle: Text(switch (engine) {
              TranslateEngine.mirai => l.engineMiraiDesc,
              TranslateEngine.chatgpt => l.engineChatgptDesc,
              TranslateEngine.codex => l.engineCodexDesc,
            }),
            onTap: () => Navigator.pop(c, engine),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return false;
  if (picked == TranslateEngine.mirai && await showMiraiDialog(context) != true) return false;
  if (!context.mounted) return false;
  if (picked == TranslateEngine.codex && await showCodexHostDialog(context) != true) return false;
  if (!context.mounted) return false;
  settings.update((s) => s.copyWith(translateEngine: picked));
  return true;
}
