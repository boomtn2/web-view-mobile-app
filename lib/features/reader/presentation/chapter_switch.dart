import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../comic/presentation/comic_translate_cubit.dart';
import '../../translate/presentation/translate_cubit.dart';
import 'reader_cubit.dart';

/// One pending navigation per reader. Do not start a load or touch the
/// current translation until the user has decided to leave the chapter.
class ChapterSwitch {
  bool _asking = false;

  Future<void> goTo(
    BuildContext context,
    String? url, {
    bool fromEnd = false,
    VoidCallback? onStay,
    Future<void>? Function()? beforeNext,
  }) async {
    if (_asking || url == null || url.isEmpty || ModalRoute.isCurrentOf(context) == false) return;
    final reader = context.read<ReaderCubit>();
    final chapter = reader.state.chapter;
    if (reader.state.loading || chapter == null || url == chapter.url || url == reader.state.url) return;
    final text = context.read<TranslateCubit>();
    final comic = context.read<ComicTranslateCubit>();
    if (text.running || comic.state.running) {
      _asking = true;
      final bool? leave;
      try {
        leave = await showDialog<bool>(
          context: context,
          builder: (c) {
            final l = c.l10n;
            return AlertDialog(
              scrollable: true,
              title: Text(l.switchTranslationTitle),
              content: Text(l.switchTranslationHint),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l.cancelAndSwitch)),
                FilledButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(l.stayAndTranslate),
                ),
              ],
            );
          },
        );
      } finally {
        _asking = false;
      }
      if (!context.mounted || reader.isClosed || reader.state.loading || !identical(reader.state.chapter, chapter)) {
        return;
      }
      if (leave != true) {
        onStay?.call();
        return;
      }
      if (text.running) text.cancel();
      if (comic.state.running) comic.cancel();
    }
    if (url == chapter.nextUrl) {
      final wait = beforeNext?.call();
      if (wait != null) {
        _asking = true;
        try {
          await wait;
        } finally {
          _asking = false;
        }
        if (!context.mounted || reader.isClosed || reader.state.loading || !identical(reader.state.chapter, chapter)) {
          return;
        }
      }
    }
    reader.goTo(url, fromEnd: fromEnd);
  }
}
