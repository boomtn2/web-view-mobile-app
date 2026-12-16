import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/reader_settings.dart';
import 'paginator.dart';
import 'reader_style.dart';
import '../../../../l10n/l10n.dart';

/// Lề trang và chiều cao dòng trạng thái dưới trang.
class PageGeometry {
  const PageGeometry({required this.padding, this.footerHeight = 28});

  final EdgeInsets padding;
  final double footerHeight;

  Size contentSize(Size page) => Size(page.width - padding.horizontal, page.height - padding.vertical - footerHeight);
}

/// Nền tô đoạn đang được đọc to.
Widget _highlight(ReaderTheme theme) => DecoratedBox(
  decoration: BoxDecoration(
    color: theme.text.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(4),
    border: Border(left: BorderSide(color: theme.secondaryText, width: 3)),
  ),
);

/// Vùng chạm trên màn hình đọc.
enum TapZone { previous, menu, next }

TapZone tapZoneFor(Offset pos, Size size, {required bool vertical}) {
  final r = vertical ? pos.dy / size.height : pos.dx / size.width;
  if (r < 0.3) return TapZone.previous;
  if (r > 0.7) return TapZone.next;
  return TapZone.menu;
}

/// Vẽ một trang đã chia. Dùng cùng [PageLayout] với bộ chia trang để chữ
/// nằm đúng như khi đo.
class ReaderPageView extends StatelessWidget {
  const ReaderPageView({
    super.key,
    required this.page,
    required this.layout,
    required this.geometry,
    required this.theme,
    required this.footerLeft,
    required this.footerRight,
    this.highlightParagraph,
  });

  /// Đoạn đang được đọc to (-1 = tiêu đề).
  final int? highlightParagraph;

  final TextPage page;
  final PageLayout layout;
  final PageGeometry geometry;
  final ReaderTheme theme;
  final String footerLeft;
  final String footerRight;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < page.blocks.length; i++) {
      final b = page.blocks[i];
      if (i > 0) children.add(SizedBox(height: layout.spacingAfter(page.blocks[i - 1])));
      final text = Text(
        b.text,
        style: b.isTitle ? layout.title : layout.body,
        textAlign: layout.align,
        textScaler: layout.scaler,
      );
      final hl = highlightParagraph;
      final lit = hl != null && (b.isTitle ? hl == -1 : b.paragraph == hl);
      children.add(
        lit
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(left: -10, right: -6, top: -2, bottom: -2, child: _highlight(theme)),
                  text,
                ],
              )
            : text,
      );
    }
    final footerStyle = TextStyle(fontSize: 12, color: theme.secondaryText);
    return ColoredBox(
      color: theme.background,
      child: Padding(
        padding: geometry.padding,
        child: DefaultTextStyle(
          style: layout.body,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRect(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ),
              SizedBox(
                height: geometry.footerHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(footerLeft, style: footerStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 12),
                    Text(footerRight, style: footerStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trang chờ khi kéo sang chương trước/sau.
class ChapterEdgePage extends StatelessWidget {
  const ChapterEdgePage({super.key, required this.theme, required this.label});

  final ReaderTheme theme;
  final String label;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: theme.background,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: theme.secondaryText)),
          const SizedBox(height: 12),
          Text(label, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    ),
  );
}

// -----------------------------------------------------------------------------
// Trượt ngang

/// Các trang xếp ngang, vuốt để trượt. Có trang chờ ở hai đầu: vuốt tới đó
/// là chuyển chương.
class SlidePageView extends StatefulWidget {
  const SlidePageView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.initialIndex,
    required this.edgeBuilder,
    required this.onPageChanged,
    this.onPastEnd,
    this.onBeforeStart,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int initialIndex;
  final Widget Function(BuildContext context, bool atEnd) edgeBuilder;
  final ValueChanged<int> onPageChanged;
  final VoidCallback? onPastEnd;
  final VoidCallback? onBeforeStart;

  @override
  State<SlidePageView> createState() => SlidePageViewState();
}

class SlidePageViewState extends State<SlidePageView> {
  int get _lead => widget.onBeforeStart != null ? 1 : 0;
  late final PageController _controller = PageController(initialPage: widget.initialIndex + _lead);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void next() => _controller.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  void previous() => _controller.previousPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  void jumpTo(int page) => _controller.jumpToPage(page + _lead);

  @override
  Widget build(BuildContext context) {
    final trail = widget.onPastEnd != null ? 1 : 0;
    return PageView.builder(
      controller: _controller,
      itemCount: widget.itemCount + _lead + trail,
      onPageChanged: (i) {
        if (_lead == 1 && i == 0) {
          widget.onBeforeStart!();
        } else if (trail == 1 && i == widget.itemCount + _lead) {
          widget.onPastEnd!();
        } else {
          widget.onPageChanged(i - _lead);
        }
      },
      itemBuilder: (context, i) {
        if (_lead == 1 && i == 0) return widget.edgeBuilder(context, false);
        if (i - _lead >= widget.itemCount) return widget.edgeBuilder(context, true);
        return widget.itemBuilder(context, i - _lead);
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Lật trang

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

// -----------------------------------------------------------------------------
// Cuộn dọc

/// Chương hiển thị liền một mạch, cuộn dọc. Cuối chương có nút chuyển chương.
class ScrollReaderView extends StatefulWidget {
  const ScrollReaderView({
    super.key,
    required this.title,
    required this.paragraphs,
    required this.settings,
    required this.initialFraction,
    required this.padding,
    required this.onProgress,
    required this.onTap,
    this.onPrevChapter,
    this.onNextChapter,
    this.streaming = false,
    this.highlightParagraph,
    this.onLongPressParagraph,
  });

  /// Đoạn đang được đọc to (-1 = tiêu đề): tô nền và tự cuộn theo.
  final int? highlightParagraph;

  /// Nhấn giữ một đoạn (-1 = tiêu đề).
  final ValueChanged<int>? onLongPressParagraph;

  final String title;
  final List<String> paragraphs;
  final ReaderSettings settings;
  final double initialFraction;
  final EdgeInsets padding;
  final ValueChanged<double> onProgress;
  final void Function(TapZone zone) onTap;
  final VoidCallback? onPrevChapter;
  final VoidCallback? onNextChapter;

  /// Chữ còn đang được thêm vào cuối (bản dịch dở): thay nút chuyển chương
  /// bằng dòng "đang dịch" để cuối trang không nhảy lên xuống.
  final bool streaming;

  @override
  State<ScrollReaderView> createState() => ScrollReaderViewState();
}

class ScrollReaderViewState extends State<ScrollReaderView> {
  final ScrollController _controller = ScrollController();
  double _fraction = 0;

  @override
  void initState() {
    super.initState();
    _fraction = widget.initialFraction;
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      final max = _controller.position.maxScrollExtent;
      _controller.jumpTo((widget.initialFraction * max).clamp(0, max));
      // Đang nghe chương này (vd. trình phát vừa sang chương mới): tới thẳng đoạn đang đọc.
      final p = widget.highlightParagraph;
      final ctx = p == null ? null : _keys[p]?.currentContext;
      if (ctx != null && !_isVisible(p!, fully: true)) Scrollable.ensureVisible(ctx, alignment: 0.15);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Khoá cho từng đoạn (tạo khi cần) để tìm đoạn đang hiện và cuộn tới đoạn đang đọc.
  final _keys = <int, GlobalKey>{};
  GlobalKey _keyFor(int p) => _keys[p] ??= GlobalKey();

  @override
  void didUpdateWidget(ScrollReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    final p = widget.highlightParagraph;
    if (p == null || p == old.highlightParagraph) return;
    // Chỉ tự cuộn khi người dùng đang theo dõi (đoạn trước đang hiện trên màn hình),
    // không giật màn hình khi họ đang cuộn xem chỗ khác.
    final prev = old.highlightParagraph;
    final following = prev == null || _isVisible(prev);
    if (!following) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[p]?.currentContext;
      if (!mounted || ctx == null || _isVisible(p, fully: true)) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.15,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Đoạn [p] có nằm trong khung nhìn không.
  bool _isVisible(int p, {bool fully = false}) {
    final box = _keys[p]?.currentContext?.findRenderObject() as RenderBox?;
    final viewport = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || viewport == null) return false;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final bottom = top + box.size.height;
    final h = viewport.size.height;
    return fully ? top >= 0 && bottom <= h : bottom > 0 && top < h;
  }

  /// Đoạn đầu tiên đang hiện trên màn hình (-1 = tiêu đề), để "nghe từ chỗ đang đọc".
  int firstVisibleParagraph() {
    final viewport = context.findRenderObject() as RenderBox?;
    if (viewport == null) return -1;
    final top = widget.padding.top;
    for (var p = -1; p < widget.paragraphs.length; p++) {
      final box = _keys[p]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (y + box.size.height > top) return p;
    }
    return -1;
  }

  void _onScroll() {
    final p = _controller.position;
    final f = p.maxScrollExtent <= 0 ? 1.0 : (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
    if ((f - _fraction).abs() > 0.002) {
      setState(() => _fraction = f);
      widget.onProgress(f);
    }
  }

  void jumpToFraction(double f) {
    if (!_controller.hasClients) return;
    _controller.jumpTo(f.clamp(0.0, 1.0) * _controller.position.maxScrollExtent);
  }

  void scrollPage(int dir) {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    final target = (p.pixels + dir * p.viewportDimension * 0.88).clamp(0.0, p.maxScrollExtent);
    _controller.animateTo(target, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  Widget _paragraph(int i, Widget text, {required double bottom}) {
    final highlighted = widget.highlightParagraph == i;
    final onLongPress = widget.onLongPressParagraph;
    Widget child = text;
    if (highlighted) {
      // Nền vẽ tràn ra ngoài lề, không đổi bố cục chữ (không chạy lại dòng).
      child = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: -10, right: -6, top: -3, bottom: -3, child: _highlight(widget.settings.theme)),
          text,
        ],
      );
    }
    return Padding(
      key: _keyFor(i),
      padding: EdgeInsets.only(bottom: bottom),
      child: onLongPress == null
          ? child
          : GestureDetector(behavior: HitTestBehavior.translucent, onLongPress: () => onLongPress(i), child: child),
    );
  }

  /// Nút sang chương trước / sau ở cuối chương. Chữ hệ thống rất to thì xếp chồng để nhãn không bị ngắt giữa từ.
  Widget _chapterButtons(BuildContext context, ButtonStyle buttonStyle) {
    final prev = OutlinedButton.icon(
      style: buttonStyle,
      icon: const Icon(Icons.chevron_left),
      label: Text(context.l10n.previousChapter),
      onPressed: widget.onPrevChapter,
    );
    final next = FilledButton.icon(
      iconAlignment: IconAlignment.end,
      icon: const Icon(Icons.chevron_right),
      label: Text(context.l10n.nextChapter),
      onPressed: widget.onNextChapter,
    );
    if (MediaQuery.textScalerOf(context).scale(16) / 16 > 1.4) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [next, const SizedBox(height: 12), prev]);
    }
    return Row(
      children: [
        Expanded(child: prev),
        const SizedBox(width: 12),
        Expanded(child: next),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final theme = s.theme;
    final body = s.bodyStyle();
    final buttonStyle = OutlinedButton.styleFrom(
      foregroundColor: theme.text,
      side: BorderSide(color: theme.secondaryText),
    );
    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => widget.onTap(
              s.tapToTurn ? tapZoneFor(d.localPosition, context.size ?? Size.zero, vertical: true) : TapZone.menu,
            ),
            child: Scrollbar(
              controller: _controller,
              child: SingleChildScrollView(
                controller: _controller,
                padding: widget.padding.add(EdgeInsets.symmetric(horizontal: s.horizontalPadding)),
                child: DefaultTextStyle(
                  style: body,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _paragraph(-1, Text(widget.title, style: s.titleStyle()), bottom: 24),
                      for (var i = 0; i < widget.paragraphs.length; i++)
                        _paragraph(
                          i,
                          Text(s.paragraphText(widget.paragraphs[i]), style: body, textAlign: s.textAlign),
                          bottom: s.paragraphSpacing,
                        ),
                      const SizedBox(height: 24),
                      if (widget.streaming)
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: theme.secondaryText),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(context.l10n.translatingMore, style: TextStyle(color: theme.secondaryText)),
                              ),
                            ],
                          ),
                        )
                      else
                        _chapterButtons(context, buttonStyle),
                      const SizedBox(height: 48),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: widget.padding.bottom > 8 ? widget.padding.bottom - 20 : 4,
            child: IgnorePointer(
              child: Text(
                widget.streaming ? context.l10n.translatingLower : '${(_fraction * 100).round()}%',
                style: TextStyle(fontSize: 12, color: theme.secondaryText),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
