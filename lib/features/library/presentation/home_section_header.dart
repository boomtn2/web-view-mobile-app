import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

/// Tiêu đề một mục ở màn chính, kèm số mục (nếu có).
class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({super.key, required this.icon, required this.title, this.count});

  final IconData icon;
  final String title;

  /// Số mục, hiện mờ cạnh tiêu đề.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.paper.cinnabar),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(color: context.paper.ink, fontWeight: FontWeight.w700),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Text('$count', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.outline)),
          ],
        ],
      ),
    );
  }
}
