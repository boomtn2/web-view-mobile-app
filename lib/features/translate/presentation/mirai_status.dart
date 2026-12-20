import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../data/mirai_activity.dart';

class MiraiStatus extends StatelessWidget {
  const MiraiStatus(this.activity, {super.key, this.progress, this.fallback});
  final MiraiActivity activity;
  final String? progress;
  final String? fallback;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: activity,
    builder: (context, _) {
      final label = activity.label(context.l10n);
      final value = label.isEmpty ? progress ?? fallback : [label, ?progress].join('\n');
      if (value == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Semantics(liveRegion: true, child: Text(value, maxLines: 8, overflow: TextOverflow.ellipsis)),
      );
    },
  );
}
