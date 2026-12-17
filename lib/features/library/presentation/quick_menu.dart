import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../ebook/presentation/add_book.dart';
import '../../explore/presentation/explore_cubit.dart';
import '../../source/domain/novel_source.dart';
import '../../source/presentation/plugins_cubit.dart';
import 'book_navigation.dart';
import 'library_cubit.dart';

/// Sáu chức năng chính ở đầu màn hình chính: đọc tiếp, tìm truyện, lọc truyện,
/// mở link, nhập ebook, nguồn truyện. Chức năng chưa dùng được (chưa đọc truyện
/// nào, chưa có nguồn) thì mờ đi.
class QuickMenu extends StatelessWidget {
  const QuickMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final last = context.select((LibraryCubit c) => c.state.history.firstOrNull);
    final sources = context.select((PluginsCubit c) => c.state.sources);
    final selected = context.select((ExploreCubit c) => c.state);
    // Cùng nguồn đang chọn ở màn Khám phá; lọc thì lấy nguồn có bộ lọc.
    final source = sources.where((s) => s.id == selected).firstOrNull ?? sources.firstOrNull;
    final NovelSource? filterSource = source?.searchFilters != null
        ? source
        : sources.where((s) => s.searchFilters != null).firstOrNull;

    final items = [
      _QuickItem(
        icon: Icons.auto_stories_outlined,
        label: l10n.quickContinue,
        detail: last?.title,
        onTap: last == null ? null : () => context.continueReading(last),
      ),
      _QuickItem(
        icon: Icons.search,
        label: l10n.searchBooks,
        detail: source?.name,
        onTap: source == null ? null : () => context.push(Routes.search(source.id)),
      ),
      _QuickItem(
        icon: Icons.tune,
        label: l10n.filterSearch,
        detail: filterSource?.name,
        onTap: filterSource == null ? null : () => context.push(Routes.filterSearch(filterSource.id)),
      ),
      _QuickItem(
        icon: Icons.link,
        label: l10n.quickOpenLink,
        detail: l10n.quickOpenLinkHint,
        onTap: () => openLinkDialog(context),
      ),
      _QuickItem(
        icon: Icons.upload_file_outlined,
        label: l10n.quickImportEbook,
        detail: l10n.quickImportEbookHint,
        onTap: () => importEbook(context),
      ),
      _QuickItem(
        icon: Icons.extension_outlined,
        label: l10n.quickSources,
        detail: l10n.quickSourcesCount(sources.length),
        onTap: () => context.push(Routes.plugins),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        children: [
          for (var row = 0; row < 2; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var col = 0; col < 3; col++) ...[
                      if (col > 0) const SizedBox(width: 8),
                      Expanded(child: items[row * 3 + col]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({required this.icon, required this.label, this.detail, this.onTap});

  final IconData icon;
  final String label;

  /// Dòng phụ nhỏ (tên truyện đọc dở, tên nguồn).
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: PaperCard(
          seed: icon.codePoint & 0xff,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 26, color: Paper.cinnabar),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(color: Paper.ink, fontWeight: FontWeight.w600),
              ),
              if (detail != null && detail!.isNotEmpty)
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
