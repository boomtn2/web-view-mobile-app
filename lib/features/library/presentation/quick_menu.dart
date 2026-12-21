import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/network/network_status.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../ebook/presentation/add_book.dart';
import '../../explore/presentation/explore_cubit.dart';
import '../../source/domain/novel_source.dart';
import '../../source/presentation/plugins_cubit.dart';
import '../domain/library_book.dart';
import 'book_navigation.dart';
import 'download_cubit.dart';
import 'library_cubit.dart';

/// Đầu màn hình chính: thẻ "Đọc tiếp" truyện đọc gần nhất (nếu có), rồi một hàng
/// năm chức năng: tìm truyện, lọc truyện, mở link, nhập ebook, tải về.
class QuickMenu extends StatelessWidget {
  const QuickMenu({super.key});

  @override
  Widget build(BuildContext context) {
    NetworkCubit? network;
    try {
      network = context.read<NetworkCubit>();
    } catch (_) {
      network = null;
    }
    if (network == null) return _buildContent(context, false);
    return BlocBuilder<NetworkCubit, NetworkState>(
      bloc: network,
      builder: (context, state) => _buildContent(context, state.offline),
    );
  }

  Widget _buildContent(BuildContext context, bool offline) {
    final last = context.select(
      (LibraryCubit c) => offline ? c.state.offline.firstOrNull : c.state.history.firstOrNull,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (last != null) ...[ContinueReadingCard(book: last, offline: offline), const SizedBox(height: 14)],
          const QuickActions(),
        ],
      ),
    );
  }
}

/// Thẻ lớn đọc tiếp truyện gần nhất: bìa, tên, chương đang đọc, nút ▶.
/// Chạm để đọc tiếp, giữ để mở trang truyện.
class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({super.key, required this.book, this.offline = false});

  final LibraryBook book;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    void open() => context.continueReading(context.read<LibraryCubit>().state.book(book.url) ?? book, offline: offline);
    final progress = book.lastProgress.clamp(0.0, 1.0);
    final sub = [book.lastChapterTitle, timeAgo(book.lastReadAt)].whereType<String>().where((s) => s.isNotEmpty);
    return PaperCard(
      seed: 31,
      onTap: open,
      onLongPress: () => context.openBook(book),
      child: Row(
        children: [
          BookCover(url: book.coverUrl, width: 60, height: 84),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.quickContinue,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: context.paper.cinnabar,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: context.paper.ink,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
                if (progress > 0) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      color: context.paper.cinnabar,
                      backgroundColor: context.paper.ink.withValues(alpha: 0.1),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          PaperIconButton(
            tooltip: l10n.quickContinue,
            icon: Icons.play_arrow,
            selected: true,
            size: 44,
            onPressed: open,
          ),
        ],
      ),
    );
  }
}

/// Hàng năm chức năng nhỏ gọn. Chức năng chưa dùng được (chưa có nguồn) thì mờ đi.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sources = context.select((PluginsCubit c) => c.state.sources);
    final selected = context.select((ExploreCubit c) => c.state);
    Future<void> openSource({required bool filter}) async {
      final plugins = context.read<PluginsCubit>();
      if (plugins.state.sources.isEmpty) await plugins.ensureLoaded();
      if (!context.mounted) return;
      final available = plugins.state.sources.where((s) => !filter || s.searchFilters != null);
      final target = available.where((s) => s.id == selected).firstOrNull ?? available.firstOrNull;
      if (target == null) {
        await context.push(Routes.plugins);
        return;
      }
      await context.push(filter ? Routes.filterSearch(target.id) : Routes.search(target.id));
    }

    // Cùng nguồn đang chọn ở màn Khám phá; lọc thì lấy nguồn có bộ lọc.
    final source = sources.where((s) => s.id == selected).firstOrNull ?? sources.firstOrNull;
    final NovelSource? filterSource = source?.searchFilters != null
        ? source
        : sources.where((s) => s.searchFilters != null).firstOrNull;

    final downloading = context.select((DownloadCubit c) => c.state.hasActive);
    final items = [
      _QuickItem(
        icon: Icons.search,
        label: l10n.searchBooks,
        hint: source?.name,
        onTap: () => openSource(filter: false),
      ),
      _QuickItem(
        icon: Icons.tune,
        label: l10n.filterSearch,
        hint: filterSource?.name,
        onTap: () => openSource(filter: true),
      ),
      _QuickItem(
        icon: Icons.link,
        label: l10n.quickOpenLink,
        hint: l10n.quickOpenLinkHint,
        onTap: () => openLinkDialog(context),
      ),
      _QuickItem(
        icon: Icons.upload_file_outlined,
        label: l10n.quickImportEbook,
        hint: l10n.quickImportEbookHint,
        onTap: () => importEbook(context),
      ),
      _QuickItem(
        icon: Icons.download_outlined,
        label: l10n.navDownloads,
        active: downloading,
        onTap: () => context.push(Routes.downloads),
      ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final item in items) Expanded(child: item)],
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({required this.icon, required this.label, this.hint, this.onTap, this.active = false});

  final bool active;
  final IconData icon;
  final String label;

  /// Gợi ý hiện khi giữ (tên nguồn, định dạng ebook...).
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Tooltip(
        message: hint ?? label,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              children: [
                PaperCard(
                  seed: icon.codePoint & 0xff,
                  padding: const EdgeInsets.all(12),
                  onTap: onTap,
                  child: Badge(
                    isLabelVisible: active,
                    child: Icon(icon, size: 24, color: context.paper.cinnabar),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: context.paper.ink,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
