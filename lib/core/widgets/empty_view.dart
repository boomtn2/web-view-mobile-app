import 'package:material_ui/material_ui.dart';

import 'paper/paper.dart';

/// Màn hình trống: biểu tượng trên một miếng giấy son giữa hai dải mây,
/// lời nhắn và (tuỳ chọn) một nút.
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 200,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(left: 0, bottom: 6, child: CloudScroll(width: 62)),
                const Positioned(right: 0, top: 8, child: CloudScroll(width: 54, flip: true)),
                PaperSurface(
                  style: PaperStyle.cinnabar,
                  seed: icon.codePoint,
                  radius: 6,
                  child: SizedBox.square(dimension: 68, child: Icon(icon, size: 34, color: context.paper.core)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    ),
  );
}
