import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../../l10n/l10n.dart';
import '../../comic/presentation/comic_translate_cubit.dart';
import '../../library/domain/chapter_repository.dart';
import '../../source/domain/book.dart';
import '../../translate/data/mirai_activity.dart';
import '../../translate/data/translator.dart';
import '../../translate/presentation/mirai_status.dart';
import '../../translate/presentation/translate_cubit.dart';
import '../domain/reader_settings.dart';
import 'reader_cubit.dart';
import 'reader_settings_cubit.dart';

/// Follow chapter links without changing the reader's current URL or history.
Future<int> translateSequence({
  required ChapterContent first,
  required int count,
  required Future<ChapterContent> Function(String) load,
  required Future<void> Function(ChapterContent, int) translate,
  required bool Function() cancelled,
  List<ChapterRef> toc = const [],
}) async {
  var chapter = first;
  final seen = <String>{};
  var completed = 0;
  while (completed < count && !cancelled() && seen.add(chapter.url)) {
    await translate(chapter, completed);
    if (cancelled()) break;
    completed++;
    if (completed >= count) break;
    var next = chapter.nextUrl;
    if (next == null || next.isEmpty) {
      final index = toc.indexWhere((e) => e.url == chapter.url);
      if (index < 0 || index + 1 >= toc.length) break;
      next = toc[index + 1].url;
    }
    if (next.isEmpty || seen.contains(next)) break;
    chapter = await load(next);
  }
  return completed;
}

Future<void> showBatchTranslation(BuildContext context) async {
  final reader = context.read<ReaderCubit>();
  final first = reader.state.chapter;
  if (first == null || reader.state.loading) return;
  final text = context.read<TranslateCubit>();
  final comic = context.read<ComicTranslateCubit>();
  final settings = context.read<ReaderSettingsCubit>().state;
  final repo = context.read<ChapterRepository>();
  var interrupted = false;
  await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BatchDialog(reader, first, text, comic, settings, repo, () => interrupted = true),
  );
  if (context.mounted && interrupted) showToast(context, context.l10n.translationCancelled);
}

class _BatchDialog extends StatefulWidget {
  const _BatchDialog(this.reader, this.first, this.text, this.comic, this.settings, this.repo, this.onStop);
  final VoidCallback onStop;
  final ReaderCubit reader;
  final ChapterContent first;
  final TranslateCubit text;
  final ComicTranslateCubit comic;
  final ReaderSettings settings;
  final ChapterRepository repo;
  @override
  State<_BatchDialog> createState() => _BatchDialogState();
}

class _BatchDialogState extends State<_BatchDialog> {
  late final text = widget.text.fork();
  late final comic = widget.comic.fork();
  int count = 5, completed = 0;
  bool running = false, stopped = false, finished = false;
  String title = '';
  MiraiActivity? activity;
  Object? error;
  bool get cancelled =>
      stopped ||
      !mounted ||
      widget.reader.isClosed ||
      widget.reader.state.loading ||
      !identical(widget.reader.state.chapter, widget.first);

  void stop() {
    if (!running || stopped) return;
    stopped = true;
    widget.onStop();
    if (text.running) text.cancel();
    if (comic.state.running) comic.cancel();
    if (completed == 0 && identical(widget.reader.state.chapter, widget.first)) {
      if (widget.text.running) widget.text.cancel();
      if (!widget.comic.isClosed && widget.comic.state.running) widget.comic.cancel();
    }
  }

  @override
  void dispose() {
    stop();
    text.close();
    comic.close();
    super.dispose();
  }

  Future<void> start() async {
    if (running || count < 1) return;
    final language = widget.reader.language;
    final book = widget.reader.state.bookUrl;
    setState(() {
      running = true;
      completed = 0;
      error = null;
    });
    try {
      final done = await translateSequence(
        first: widget.first,
        count: count,
        load: widget.repo.get,
        toc: widget.reader.state.toc?.index.chapters ?? const [],
        cancelled: () => cancelled,
        translate: (chapter, i) async {
          setState(() {
            title = chapter.title;
            activity = chapter.isComic ? (i == 0 ? widget.comic : comic).mirai : (i == 0 ? widget.text : text).mirai;
          });
          if (chapter.isComic && widget.settings.translateEngine == TranslateEngine.chatgpt) {
            throw TranslateException(tr.comicNeedsCodex);
          }
          if (i == 0 && !widget.text.state.enabled) widget.text.setEnabled(true);
          if (chapter.isComic) {
            final worker = i == 0 ? widget.comic : comic;
            if (worker.state.running) {
              await worker.stream.firstWhere((s) => !s.running);
            } else {
              await worker.translate(chapter, language, book: book, mode: widget.settings.comicTranslateMode);
            }
            if (worker.state.error case final Object e) throw TranslateException(e.toString());
          } else {
            final worker = i == 0 ? widget.text : text;
            if (worker.running) {
              await worker.stream.firstWhere((s) => s.translated != null || s.error != null);
            } else {
              await worker.translate(chapter, language);
            }
            if (worker.state.error case final Object e) throw TranslateException(e.toString());
          }
          if (!cancelled) setState(() => completed = i + 1);
        },
      );
      if (!cancelled) {
        setState(() {
          completed = done;
          finished = true;
        });
      }
    } catch (e) {
      if (!cancelled) setState(() => error = e);
    } finally {
      if (mounted && !stopped) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BlocListener<ReaderCubit, ReaderState>(
      bloc: widget.reader,
      listenWhen: (_, s) => s.loading,
      listener: (c, s) {
        stop();
        Navigator.pop(c, running);
      },
      child: PopScope<bool>(
        onPopInvokedWithResult: (popped, _) {
          if (popped) stop();
        },
        child: AlertDialog(
          scrollable: true,
          title: Text(l.batchTranslate),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!running && !finished) ...[
                Text(l.batchHint),
                TextFormField(
                  initialValue: count.toString(),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: l.batchCount),
                  onChanged: (v) => setState(() => count = int.tryParse(v) ?? 0),
                ),
              ],
              if (running || finished || error != null) ...[
                Text('${finished ? l.done : title} · $completed/$count'),
                if (running) const LinearProgressIndicator(),
                if (running && activity != null) MiraiStatus(activity!),
              ],
              if (error != null)
                Text(l.errorWithDetail(error!), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                stop();
                Navigator.pop(context, running);
              },
              child: Text(finished ? l.done : l.cancel),
            ),
            if (!running && !finished)
              FilledButton(
                onPressed: count < 1 ? null : start,
                child: Text(error == null ? l.batchTranslate : l.retry),
              ),
          ],
        ),
      ),
    );
  }
}
