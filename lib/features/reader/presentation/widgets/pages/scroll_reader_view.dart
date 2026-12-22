import 'package:material_ui/material_ui.dart';

import '../../../../../l10n/l10n.dart';
import '../../../domain/reader_settings.dart';
import '../reader_style.dart';
import 'page_common.dart';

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
  late final _fraction = ValueNotifier<double>(widget.initialFraction);
  int _seekId = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final p = widget.highlightParagraph;
      if (p != null) {
        _follow(p, ++_seekId, animate: false);
      } else if (widget.initialFraction > 0) {
        jumpToFraction(widget.initialFraction);
      }
    });
  }

  @override
  void dispose() {
    _fraction.dispose();
    _controller.dispose();
    super.dispose();
  }

  // Khoá cho từng đoạn (tạo khi cần) để tìm đoạn đang hiện và cuộn tới đoạn đang đọc.
  final _keys = <int, GlobalKey>{};
  bool _cleanupPending = false;

  GlobalKey _keyFor(int p) {
    if (!_cleanupPending) {
      _cleanupPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _cleanupPending = false;
        _keys.removeWhere((_, key) => key.currentContext == null);
      });
    }
    return _keys[p] ??= GlobalKey();
  }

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
    final id = ++_seekId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(p, id));
  }

  // Khi đoạn TTS chưa được dựng, ước lượng vị trí rồi chỉnh theo các đoạn
  // thực tế sau mỗi lần layout. Dừng ngay nếu người đọc tự cuộn.
  void _follow(int p, int id, {bool animate = true, int attempt = 0}) {
    if (!mounted ||
        id != _seekId ||
        !_controller.hasClients ||
        widget.highlightParagraph != p ||
        p < -1 ||
        p >= widget.paragraphs.length) {
      return;
    }
    final ctx = _keys[p]?.currentContext;
    if (ctx != null) {
      if (!_isVisible(p, fully: true)) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.15,
          duration: animate && attempt == 0 ? const Duration(milliseconds: 350) : Duration.zero,
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    if (attempt >= 10) return;
    final pos = _controller.position;
    final first = firstVisibleParagraph();
    final mean = (pos.maxScrollExtent + pos.viewportDimension) / (widget.paragraphs.length + 2);
    final offset = (pos.pixels + (p - first) * mean).clamp(0.0, pos.maxScrollExtent);
    if ((offset - pos.pixels).abs() < 0.5) return;
    _controller.jumpTo(offset);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(p, id, animate: false, attempt: attempt + 1));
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
    for (final p in _keys.keys.toList()..sort()) {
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
    if ((f - _fraction.value).abs() > 0.002) {
      _fraction.value = f;
      widget.onProgress(f);
    }
  }

  void jumpToFraction(double f) {
    final id = ++_seekId;
    void seek(int pass) {
      if (!mounted || !_controller.hasClients || id != _seekId) return;
      final pos = _controller.position;
      final target = f.clamp(0.0, 1.0) * pos.maxScrollExtent;
      if ((pos.pixels - target).abs() < 1) return;
      _controller.jumpTo(target);
      if (pass < 4) WidgetsBinding.instance.addPostFrameCallback((_) => seek(pass + 1));
    }

    seek(0);
  }

  void scrollPage(int dir) {
    _seekId++;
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
          Positioned(left: -10, right: -6, top: -3, bottom: -3, child: readingHighlight(widget.settings.theme)),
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
              child: NotificationListener<ScrollStartNotification>(
                onNotification: (n) {
                  if (n.dragDetails != null) _seekId++;
                  return false;
                },
                child: DefaultTextStyle(
                  style: body,
                  child: ListView.builder(
                    controller: _controller,
                    padding: widget.padding.add(EdgeInsets.symmetric(horizontal: s.horizontalPadding)),
                    itemCount: widget.paragraphs.length + 2,
                    itemBuilder: (context, index) {
                      if (index == 0) return _paragraph(-1, Text(widget.title, style: s.titleStyle()), bottom: 24);
                      final i = index - 1;
                      if (i < widget.paragraphs.length) {
                        return _paragraph(
                          i,
                          Text(s.paragraphText(widget.paragraphs[i]), style: body, textAlign: s.textAlign),
                          bottom: s.paragraphSpacing,
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 24, bottom: 48),
                        child: widget.streaming
                            ? ConstrainedBox(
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
                                      child: Text(
                                        context.l10n.translatingMore,
                                        style: TextStyle(color: theme.secondaryText),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : _chapterButtons(context, buttonStyle),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: widget.padding.bottom > 8 ? widget.padding.bottom - 20 : 4,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _fraction,
                builder: (context, f, _) => Text(
                  widget.streaming ? context.l10n.translatingLower : '${(f * 100).round()}%',
                  style: TextStyle(fontSize: 12, color: theme.secondaryText),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
