import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/storage/comic_files.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../l10n/l10n.dart';
import '../../reader/domain/reader_settings.dart';
import '../data/comic_archive.dart';
import '../domain/comic_review.dart';
import 'comic_review_page.dart';
import 'comic_translate_cubit.dart';
import 'comic_view.dart';

class ComicHistory extends StatefulWidget {
  const ComicHistory({super.key});
  @override
  State<ComicHistory> createState() => _ComicHistoryState();
}

class _ComicHistoryState extends State<ComicHistory> {
  var files = ComicArchive.history();
  @override
  Widget build(BuildContext context) => FutureBuilder<List<File>>(
    future: files,
    builder: (context, s) {
      if (s.hasError) return Center(child: Text('${s.error}'));
      final list = s.data;
      if (list == null) return const Center(child: CircularProgressIndicator());
      if (list.isEmpty) return Center(child: Text(context.l10n.comicHistoryEmpty));
      return ListView.builder(
        itemCount: list.length,
        itemBuilder: (context, i) => FutureBuilder<ComicArchive?>(
          key: ValueKey(list[i].path),
          future: ComicArchive.read(list[i]),
          builder: (context, result) {
            final archive = result.data;
            if (archive == null) return const SizedBox(height: 72);
            final l = context.l10n;
            final c = archive.chapter;
            final title = c.title.isEmpty ? c.url : c.title;
            return ListTile(
              leading: Icon(archive.complete ? Icons.offline_pin_outlined : Icons.timelapse),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${c.bookTitle} · ${l.comicPageCount(c.images.length)} · ${archive.complete ? l.comicOffline : l.comicIncomplete}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: l.comicDelete,
                onPressed: () async {
                  if (!await confirm(context, title: l.comicDeleteTitle, message: l.comicDeleteMessage(title))) {
                    return;
                  }
                  await ComicFiles(c.url).remove();
                  await ComicReview.remove(c.url);
                  if (mounted) {
                    setState(() {
                      files = ComicArchive.history();
                    });
                  }
                },
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BlocProvider(
                    create: (_) => ComicTranslateCubit.offline(archive),
                    child: Scaffold(
                      appBar: AppBar(
                        title: Text(title),
                        actions: [
                          IconButton(
                            tooltip: l.chapterReview,
                            icon: const Icon(Icons.auto_stories_outlined),
                            onPressed: () => Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ComicReviewPage(chapter: c, language: archive.language, archive: archive),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l.comicDialogue,
                            icon: const Icon(Icons.headphones_outlined),
                            onPressed: () => Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ComicReviewPage(
                                  chapter: c,
                                  language: archive.language,
                                  archive: archive,
                                  dialogue: true,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      body: ComicReaderView(
                        // OCR có thể bị ngắt giữa chương. Trang chưa dịch vẫn hiển thị ảnh gốc.
                        images: c.images,
                        referer: c.url,
                        theme: const ReaderSettings().theme,
                        initialFraction: 0,
                        padding: EdgeInsets.zero,
                        onProgress: (_) {},
                        onTap: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
