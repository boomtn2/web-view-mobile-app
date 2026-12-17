import 'package:material_ui/material_ui.dart';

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
