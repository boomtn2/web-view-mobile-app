import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';

/// Một dòng truyện trong danh sách; chạm để mở chi tiết.
class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book});

  final BookSummary book;

  @override
  Widget build(BuildContext context) {
    final sub = [
      if (book.author.isNotEmpty) book.author,
      [
        book.tag,
        book.status,
        if (book.views.isNotEmpty) context.l10n.viewsCount(book.views),
      ].where((s) => s.isNotEmpty).join(' · '),
    ].where((s) => s.isNotEmpty).join('\n');
    return PaperFrame(
      seed: book.url.hashCode & 0xff,
      child: ListTile(
        leading: BookCover(url: book.coverUrl, width: 40, height: 56),
        title: Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: sub.isEmpty ? null : Text(sub),
        isThreeLine: sub.contains('\n'),
        onTap: () => context.push(Routes.book(book.url, title: book.title), extra: book.toJson()),
      ),
    );
  }
}
