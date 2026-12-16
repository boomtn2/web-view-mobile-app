import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';
import 'paper_surface.dart';

/// Hành vi "ấn như bìa giấy": chạm xuống thì tờ giấy lún bằng độ dày của nó
/// (độ dày và bóng đổ biến mất, chỉ còn bóng tiếp xúc); nhả ra thì bật lên
/// theo lò xo bản lề, vượt đà một chút rồi lặng.
class _PressablePaper extends StatefulWidget {
  const _PressablePaper({
    required this.onPressed,
    required this.style,
    required this.child,
    required this.seed,
    this.onLongPress,
    this.lift = 1,
    this.thickness = 2.5,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final PaperStyle style;
  final Widget child;
  final int seed;
  final double lift;
  final double thickness;
  final String? tooltip;

  @override
  State<_PressablePaper> createState() => _PressablePaperState();
}

class _PressablePaperState extends State<_PressablePaper> with SingleTickerProviderStateMixin {
  late final _press = AnimationController(vsync: this, lowerBound: -0.3, upperBound: 1);

  bool get _enabled => widget.onPressed != null || widget.onLongPress != null;

  void _down() {
    _press.animateTo(1, duration: const Duration(milliseconds: 70), curve: Curves.easeOut);
  }

  void _up() {
    // Từ "đang lún" về 0 theo lò xo: đi qua 0, nhô lên một chút rồi lặng.
    final from = _press.value;
    _press.animateWith(_SpringBack(from));
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    Widget result = AnimatedBuilder(
      animation: _press,
      child: widget.child,
      builder: (context, child) {
        final p = _press.value;
        final t = widget.thickness;
        return Transform.translate(
          offset: Offset(0.5 * t * p, t * p),
          child: CustomPaint(
            painter: PaperSurfacePainter(
              style: widget.style,
              lift: enabled ? widget.lift : 0,
              pressed: enabled ? p : 1,
              seed: widget.seed,
              radius: 4,
              thickness: t,
            ),
            child: child,
          ),
        );
      },
    );
    if (!enabled) {
      // In mù: phẳng, nhạt, không bóng.
      result = Opacity(opacity: 0.45, child: result);
    }
    result = Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _down() : null,
          onTapUp: enabled ? (_) => _up() : null,
          onTapCancel: enabled ? _up : null,
          onTap: widget.onPressed,
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  _up();
                  widget.onLongPress!();
                },
          child: result,
        ),
      ),
    );
    final tip = widget.tooltip;
    return tip == null ? result : Tooltip(message: tip, child: result);
  }
}

/// Mô phỏng thả lò xo từ [from] về 0 theo [paperSpring] trong ~0.55s.
class _SpringBack extends Simulation {
  _SpringBack(this.from);

  final double from;
  static const _duration = 0.55;

  @override
  double x(double time) {
    final t = (time / _duration).clamp(0.0, 1.0);
    return from * (1 - paperSpring.transform(t));
  }

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => time >= _duration;
}

Color _onStyle(PaperStyle s) => s.face.computeLuminance() < 0.3 ? Paper.core : Paper.ink;

/// Nút giấy cắt. Mặc định là nút chính màu son; [PaperButton.plain] là giấy kem.
class PaperButton extends StatelessWidget {
  const PaperButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
    this.style = PaperStyle.cinnabar,
    this.seed = 3,
    this.dense = false,
  });

  const PaperButton.plain({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
    this.seed = 5,
    this.dense = false,
  }) : style = PaperStyle.card;

  final VoidCallback? onPressed;
  final Widget label;
  final Widget? icon;
  final PaperStyle style;
  final int seed;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final fg = _onStyle(style);
    final icon = this.icon;
    return _PressablePaper(
      onPressed: onPressed,
      style: style,
      seed: seed,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: dense ? 36 : 46, minWidth: 64),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 20, vertical: 8),
          child: IconTheme.merge(
            data: IconThemeData(color: fg, size: 20),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: fg,
                fontFamily: Paper.serif,
                fontWeight: FontWeight.w600,
                fontSize: dense ? 13.5 : 15,
                letterSpacing: 0.8,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[icon, const SizedBox(width: 8)],
                  Flexible(child: label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút biểu tượng vuông bằng giấy; [selected] đổi sang giấy son.
class PaperIconButton extends StatelessWidget {
  const PaperIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.selected = false,
    this.selectedIcon,
    this.size = 40,
    this.seed = 7,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool selected;
  final double size;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final style = selected ? PaperStyle.cinnabar : PaperStyle.card;
    return _PressablePaper(
      onPressed: onPressed,
      style: style,
      seed: seed,
      lift: 0.6,
      thickness: 2,
      tooltip: tooltip,
      child: SizedBox.square(
        dimension: size,
        child: Icon(selected ? (selectedIcon ?? icon) : icon, size: size * 0.5, color: _onStyle(style)),
      ),
    );
  }
}

/// Ô giấy có biểu tượng và nhãn bên dưới (thanh công cụ trình đọc...).
class PaperTile extends StatelessWidget {
  const PaperTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.seed = 11,
    this.width = 72,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final int seed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final style = selected ? PaperStyle.cinnabar : PaperStyle.card;
    final fg = _onStyle(style);
    return _PressablePaper(
      onPressed: onPressed,
      style: style,
      seed: seed,
      lift: 0.7,
      thickness: 2,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 3),
              // Ô rộng cố định: chữ to (cỡ chữ hệ thống lớn) thì thu nhỏ nhãn cho vừa, không cắt cụt.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(color: fg, fontFamily: Paper.serif, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ giấy bấm được (mục danh sách, bìa truyện...).
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.style = PaperStyle.card,
    this.seed = 13,
    this.padding = const EdgeInsets.all(10),
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final PaperStyle style;
  final int seed;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    if (onTap == null && onLongPress == null) {
      return PaperSurface(style: style, seed: seed, child: body);
    }
    return _PressablePaper(
      onPressed: onTap,
      onLongPress: onLongPress,
      style: style,
      seed: seed,
      lift: 0.8,
      thickness: 2,
      child: body,
    );
  }
}

/// Khung giấy cho một dòng danh sách (ListTile...): một thẻ kem nổi trên trang.
/// Hiệu ứng chạm của Material được vẽ trên mặt giấy, không bị che.
class PaperFrame extends StatelessWidget {
  const PaperFrame({
    super.key,
    required this.child,
    this.seed = 1,
    this.style = PaperStyle.card,
    this.margin = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  });

  final Widget child;
  final int seed;
  final PaperStyle style;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: PaperSurface(
      style: style,
      lift: 0.8,
      seed: seed,
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
