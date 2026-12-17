import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Lật trang như sách: trang trên quay quanh gáy bên trái, lộ trang dưới.
/// Kéo theo ngón tay; thả ra thì lật tiếp hoặc trả về tuỳ quãng kéo và tốc độ.
class FlipPageView extends StatefulWidget {
  const FlipPageView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.initialIndex,
    required this.onPageChanged,
    this.onPastEnd,
    this.onBeforeStart,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int initialIndex;
  final ValueChanged<int> onPageChanged;
  final VoidCallback? onPastEnd;
  final VoidCallback? onBeforeStart;

  @override
  State<FlipPageView> createState() => FlipPageViewState();
}

class FlipPageViewState extends State<FlipPageView> with SingleTickerProviderStateMixin {
  late int _index = widget.initialIndex.clamp(0, math.max(0, widget.itemCount - 1));
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  /// +1: đang lật tới, -1: đang lật lui, 0: đứng yên.
  int _dir = 0;
  double _dragDx = 0;
  bool _blocked = false;
  bool _busy = false;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  bool _begin(int dir) {
    if (dir > 0 && _index >= widget.itemCount - 1) {
      widget.onPastEnd?.call();
      return false;
    }
    if (dir < 0 && _index <= 0) {
      widget.onBeforeStart?.call();
      return false;
    }
    setState(() => _dir = dir);
    _anim.value = 0;
    return true;
  }

  Future<void> _finish(bool complete) async {
    _busy = true;
    if (complete) {
      await _anim.animateTo(1, curve: Curves.easeOut);
      if (!mounted) return;
      setState(() {
        _index += _dir;
        _dir = 0;
      });
      _anim.value = 0;
      widget.onPageChanged(_index);
    } else {
      await _anim.animateBack(0, curve: Curves.easeOut);
      if (!mounted) return;
      setState(() => _dir = 0);
    }
    _busy = false;
  }

  void next() {
    if (_busy || _dir != 0) return;
    if (_begin(1)) _finish(true);
  }

  void previous() {
    if (_busy || _dir != 0) return;
    if (_begin(-1)) _finish(true);
  }

  void jumpTo(int page) {
    if (_busy || _dir != 0 || widget.itemCount == 0) return;
    setState(() => _index = page.clamp(0, widget.itemCount - 1));
    widget.onPageChanged(_index);
  }

  void _onDragStart(DragStartDetails d) {
    if (_busy) return;
    _dragDx = 0;
    _blocked = false;
  }

  void _onDragUpdate(DragUpdateDetails d, double width) {
    if (_busy || _blocked) return;
    _dragDx += d.delta.dx;
    if (_dir == 0) {
      if (_dragDx.abs() < 6) return;
      if (!_begin(_dragDx < 0 ? 1 : -1)) {
        _blocked = true;
        return;
      }
    }
    _anim.value = (-_dragDx * _dir / width).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails d) {
    if (_busy || _dir == 0) return;
    final v = -(d.primaryVelocity ?? 0) * _dir; // > 0: cùng chiều lật
    final complete = v > 500 || (v > -300 && _anim.value > 0.35);
    _finish(complete);
  }

  Widget _flipping(Widget child, double t) {
    final angle = -t * math.pi / 2;
    return Transform(
      alignment: Alignment.centerLeft,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0008)
        ..rotateY(angle),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          IgnorePointer(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.35 * t)),
          ),
        ],
      ),
    );
  }

  /// Bóng đổ trên trang dưới, mờ dần khi trang trên lật xong.
  Widget _under(Widget child, double t) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      IgnorePointer(
        child: ColoredBox(color: Colors.black.withValues(alpha: 0.18 * (1 - t))),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: (d) => _onDragUpdate(d, c.maxWidth),
        onHorizontalDragEnd: _onDragEnd,
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            if (_dir > 0) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  _under(widget.itemBuilder(context, _index + 1), t),
                  _flipping(widget.itemBuilder(context, _index), t),
                ],
              );
            }
            if (_dir < 0) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  _under(widget.itemBuilder(context, _index), 1 - t),
                  _flipping(widget.itemBuilder(context, _index - 1), 1 - t),
                ],
              );
            }
            return widget.itemBuilder(context, _index);
          },
        ),
      ),
    );
  }
}
