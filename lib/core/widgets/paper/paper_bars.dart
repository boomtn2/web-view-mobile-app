import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';
import 'ornaments.dart';
import 'paper_surface.dart';

/// Thanh tiêu đề giấy: triện son (tuỳ chọn) trước tiêu đề, dải hồi văn ở đáy.
class PaperAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PaperAppBar({super.key, required this.title, this.seal, this.actions, this.leading, this.bottom});

  final Widget title;

  /// Một (hoặc hai) chữ Hán in trong triện son, ví dụ '藏'.
  final String? seal;
  final List<Widget>? actions;
  final Widget? leading;
  final PreferredSizeWidget? bottom;

  static const _band = 11.0;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + _band + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final seal = this.seal;
    final bottom = this.bottom;
    return AppBar(
      leading: leading,
      actions: [...?actions, const SizedBox(width: 4)],
      flexibleSpace: PaperBackground(color: context.paper.page),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seal != null) ...[SealStamp(seal, size: 28), const SizedBox(width: 12)],
          Flexible(child: title),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(_band + (bottom?.preferredSize.height ?? 0)),
        child: Column(
          children: [
            ?bottom,
            const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 2), child: FretBand(height: 9)),
          ],
        ),
      ),
    );
  }
}

@immutable
class PaperNavItem {
  const PaperNavItem({required this.icon, required this.label, this.selectedIcon, this.badge = false});

  final IconData icon;
  final IconData? selectedIcon;
  final String label;

  /// Chấm son nhỏ trên biểu tượng (có việc đang chạy...).
  final bool badge;
}

/// Thanh điều hướng giấy: mục được chọn có một thẻ son bật dựng lên quanh
/// bản lề ở đáy (vượt đà rồi lặng); khi bỏ chọn thẻ gập nằm xuống.
class PaperNavBar extends StatelessWidget {
  const PaperNavBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  final List<PaperNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => PaperBackground(
    color: context.paper.page,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.paper.cutLine)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(8, 3, 8, 0), child: FretBand(height: 8)),
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavItem(
                        item: items[i],
                        selected: i == selectedIndex,
                        seed: 21 + i,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.item, required this.selected, required this.seed, required this.onTap});

  final PaperNavItem item;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> with SingleTickerProviderStateMixin {
  late final _hinge = AnimationController(
    vsync: this,
    value: widget.selected ? 1 : 0,
    duration: const Duration(milliseconds: 650),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final _angle = CurvedAnimation(parent: _hinge, curve: paperSpring, reverseCurve: Curves.easeInCubic);

  @override
  void didUpdateWidget(_NavItem old) {
    super.didUpdateWidget(old);
    if (widget.selected != old.selected) widget.selected ? _hinge.forward() : _hinge.reverse();
  }

  @override
  void dispose() {
    _angle.dispose();
    _hinge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final selected = widget.selected;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 58,
              height: 34,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _angle,
                      // Chỉ xoay lớp đã vẽ, không dựng lại nền và bóng từng frame.
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: const Size(58, 34),
                          painter: PaperSurfacePainter(
                            style: PaperStyle.cinnabar,
                            colors: context.paper,
                            shadows: false,
                            seed: widget.seed,
                            radius: 5,
                            thickness: 2,
                          ),
                        ),
                      ),
                      builder: (context, child) {
                        final v = _angle.value;
                        if (v <= 0.001) return const SizedBox.shrink();
                        // Chiếu độ cao của tấm giấy lên mặt phẳng, giữ cố định cạnh đáy.
                        return Transform.scale(
                          alignment: Alignment.bottomCenter,
                          scaleY: math.sin(v * math.pi / 2),
                          child: child,
                        );
                      },
                    ),
                  ),
                  Icon(
                    selected ? (item.selectedIcon ?? item.icon) : item.icon,
                    color: selected ? context.paper.core : context.paper.inkSoft,
                    size: 22,
                  ),
                  if (item.badge)
                    Positioned(
                      right: 12,
                      top: 4,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: selected ? context.paper.gold : context.paper.cinnabar,
                          shape: BoxShape.circle,
                          border: Border.all(color: context.paper.cut, width: 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // Thanh cao cố định: cỡ chữ hệ thống lớn thì thu nhỏ nhãn cho vừa thay vì tràn.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: Paper.serif,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? context.paper.cinnabarDeep : context.paper.inkSoft,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
