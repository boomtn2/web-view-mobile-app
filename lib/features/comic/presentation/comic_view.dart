import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/storage/disk_cache.dart';
import '../../../core/widgets/cached_image.dart';
import '../../../l10n/l10n.dart';
import '../../reader/domain/reader_settings.dart';
import '../../reader/presentation/widgets/pages/page_common.dart';
import '../../reader/presentation/widgets/reader_panels.dart';
import '../../translate/presentation/mirai_status.dart';
import '../domain/comic_image_mode.dart';
import '../domain/comic_text.dart';
import 'comic_translate_cubit.dart';

/// Chương truyện tranh: các trang ảnh nối liền, cuộn dọc. Khi bật dịch, bản
/// dịch được phủ lên đúng khung chữ gốc của từng trang.
class ComicReaderView extends StatefulWidget {
  const ComicReaderView({
    super.key,
    required this.images,
    required this.referer,
    required this.theme,
    this.imageMode = ComicImageMode.fitWidth,
    this.imageScale = 1,
    required this.initialFraction,
    required this.padding,
    required this.onProgress,
    required this.onTap,
    this.onPrevChapter,
    this.onNextChapter,
  });

  final List<String> images;

  /// Trang chương: gửi làm Referer khi tải ảnh (nhiều trang chặn ảnh nếu thiếu).
  final String referer;
  final ReaderTheme theme;
  final ComicImageMode imageMode;
  final double imageScale;
  final double initialFraction;
  final EdgeInsets padding;
  final ValueChanged<double> onProgress;
  final void Function(TapZone zone) onTap;
  final VoidCallback? onPrevChapter;
  final VoidCallback? onNextChapter;

  @override
  State<ComicReaderView> createState() => ComicReaderViewState();
}

// Dùng tổng thật thay vì ngoại suy từ chiều cao vài ảnh đang hiện.
class _PageDelegate extends SliverChildBuilderDelegate {
  _PageDelegate(super.builder, this.total, int count) : super(childCount: count);
  final double total;

  @override
  double estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => total;
}

class ComicReaderViewState extends State<ComicReaderView> {
  ScrollController? _controller;
  double _fraction = 0;
  List<double> _heights = const [];
  double _top = 0;
  bool _restoring = false;
  bool _scheduled = false;
  Timer? _saveTimer;
  ({int index, double part})? _resume;
  String get _key => 'comic-position:v1:${widget.referer}';

  @override
  void initState() {
    super.initState();
    _fraction = widget.initialFraction;
    if (widget.initialFraction > 0) {
      _restoring = true;
      unawaited(_restore());
    }
  }

  Future<void> _restore() async {
    try {
      final data = await DiskCache.comic.readJson(_key);
      if (!mounted) return;
      if (data case {'fraction': final num f, 'index': final int i, 'part': final num part, 'url': final String url}) {
        // Routes.read làm tròn tiến độ tới 4 chữ số thập phân.
        if (f.toStringAsFixed(4) == _fraction.toStringAsFixed(4) &&
            i >= 0 &&
            i < widget.images.length &&
            widget.images[i] == url &&
            part >= 0 &&
            part <= 1) {
          _resume = (index: i, part: part.toDouble());
        }
      }
    } on Exception {
      // Chương cũ hoặc cache đã bị dọn: dùng phần trăm đã lưu trong thư viện.
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  // Vị trí tương đối trong ảnh không đổi khi kích thước màn hình hoặc ảnh thay đổi.
  ({int index, double part})? _anchor(double pixels) {
    var y = pixels - _top;
    if (y < 0) return null;
    for (var i = 0; i < _heights.length; i++) {
      if (y < _heights[i]) return (index: i, part: y / _heights[i]);
      y -= _heights[i];
    }
    return null;
  }

  Future<void> _savePosition(ScrollPosition position) async {
    if (_fraction <= 0) return;
    final anchor = _anchor(position.pixels);
    if (anchor == null || anchor.index >= widget.images.length) return;
    try {
      await DiskCache.comic.writeJson(_key, {
        'fraction': _fraction,
        'index': anchor.index,
        'part': anchor.part,
        'url': widget.images[anchor.index],
      });
    } on Exception {
      // Phần trăm trong thư viện vẫn dùng được nếu không ghi được cache.
    }
  }

  void _aspectChanged() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _controller!.position;
    final f = p.maxScrollExtent <= 0 ? 1.0 : (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
    if ((f - _fraction).abs() >= 0.0001) {
      _fraction = f;
      widget.onProgress(f);
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 350), () => _savePosition(p));
    }
  }

  void jumpToFraction(double f) {
    final controller = _controller;
    if (controller == null || !controller.hasClients) return;
    controller.jumpTo(f.clamp(0.0, 1.0) * controller.position.maxScrollExtent);
  }

  /// Cuộn một màn hình (chạm hai đầu màn hình).
  void scrollPage(int dir) {
    final controller = _controller;
    if (controller == null || !controller.hasClients) return;
    final p = controller.position;
    final target = (p.pixels + dir * p.viewportDimension * 0.85).clamp(0.0, p.maxScrollExtent);
    controller.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) return const SizedBox.expand();
    final images = widget.images;
    final ratios = context.select(
      (ComicTranslateCubit c) => [for (final url in images) c.state.pages[url]?.aspectRatio],
    );
    final secondary = widget.theme.secondaryText;
    return LayoutBuilder(
      builder: (context, c) {
        final viewportHeight = math.max(1.0, c.maxHeight - widget.padding.vertical);
        final header = widget.onPrevChapter == null ? 8.0 : 48.0;
        final footer = widget.onNextChapter == null ? 72.0 : 96.0;
        final position = _controller?.hasClients == true ? _controller!.position : null;
        final anchor = position == null ? _resume : _anchor(position.pixels);
        _top = widget.padding.top + header;
        _heights = [
          for (var i = 0; i < images.length; i++)
            _pageHeight(c.maxWidth, viewportHeight, _aspects[images[i]] ?? ratios[i] ?? 0.75),
        ];
        final total = header + _heights.fold(0.0, (sum, h) => sum + h) + footer;
        final max = math.max(0.0, total - viewportHeight);
        final target = anchor != null && anchor.index < images.length
            ? _heights.take(anchor.index).fold(_top, (sum, h) => sum + h) + _heights[anchor.index] * anchor.part
            : position?.pixels ?? _fraction * max;
        _controller ??= ScrollController(
          initialScrollOffset: target.clamp(0.0, max),
          keepScrollOffset: false,
          onDetach: (p) {
            if (_saveTimer?.isActive == true) {
              _saveTimer!.cancel();
              unawaited(_savePosition(p));
            }
          },
        )..addListener(_onScroll);
        if (position != null && anchor != null && (target - position.pixels).abs() > 0.01) {
          position.correctBy(target.clamp(0.0, max) - position.pixels);
        }
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (d) => widget.onTap(tapZoneFor(d.localPosition, c.biggest, vertical: true)),
          // Nhấn giữ: xem ảnh gốc, thả tay thì hiện lại bản dịch.
          onLongPressStart: (_) => context.read<ComicTranslateCubit>().setShowOriginal(true),
          onLongPressEnd: (_) => context.read<ComicTranslateCubit>().setShowOriginal(false),
          onLongPressCancel: () => context.read<ComicTranslateCubit>().setShowOriginal(false),
          child: CustomScrollView(
            controller: _controller,
            // Tải trước khoảng hai màn hình ảnh phía dưới.
            scrollCacheExtent: ScrollCacheExtent.pixels(c.maxHeight * 2),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(top: widget.padding.top, bottom: widget.padding.bottom),
                sliver: SliverVariedExtentList(
                  itemExtentBuilder: (i, _) => i == 0
                      ? header
                      : i == images.length + 1
                      ? footer
                      : i > images.length
                      ? null
                      : _heights[i - 1],
                  delegate: _PageDelegate(
                    (context, i) {
                      if (i == 0) {
                        return widget.onPrevChapter == null
                            ? const SizedBox(height: 8)
                            : TextButton.icon(
                                onPressed: widget.onPrevChapter,
                                icon: Icon(Icons.keyboard_arrow_up, color: secondary),
                                label: Text(context.l10n.previousChapter, style: TextStyle(color: secondary)),
                              );
                      }
                      if (i == images.length + 1) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: widget.onNextChapter == null
                              ? Center(
                                  child: Text(context.l10n.ttsBookEnded, style: TextStyle(color: secondary)),
                                )
                              : Center(
                                  child: FilledButton.icon(
                                    onPressed: widget.onNextChapter,
                                    icon: const Icon(Icons.keyboard_arrow_down),
                                    label: Text(context.l10n.nextChapter),
                                  ),
                                ),
                        );
                      }
                      final url = images[i - 1];
                      return ComicPageView(
                        key: ValueKey(url),
                        url: url,
                        referer: widget.referer,
                        background: secondary,
                        height: _heights[i - 1],
                        maxWidth: c.maxWidth * widget.imageScale,
                        onAspectChanged: _aspectChanged,
                      );
                    },
                    total,
                    images.length + 2,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _pageHeight(double width, double viewport, double ratio) {
    final height = width * widget.imageScale / (ratio > 0 ? ratio : 0.75);
    return widget.imageMode == ComicImageMode.fitPage ? math.min(height, viewport) : height;
  }
}

/// Tỉ lệ ảnh đã biết (rộng / cao), để trang giữ đúng chiều cao khi cuộn lại.
final _aspects = <String, double>{};

/// Một trang ảnh, kèm lớp bản dịch (nếu đang bật dịch và trang đã có chữ).
class ComicPageView extends StatefulWidget {
  const ComicPageView({
    super.key,
    required this.url,
    required this.referer,
    required this.background,
    required this.height,
    required this.maxWidth,
    required this.onAspectChanged,
  });

  final String url;
  final String referer;
  final Color background;
  final double height;
  final double maxWidth;
  final VoidCallback onAspectChanged;

  @override
  State<ComicPageView> createState() => _ComicPageViewState();
}

class _ComicPageViewState extends State<ComicPageView> {
  late ImageProvider _image;
  int? _decodeWidth;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      final a = info.image.width / info.image.height;
      if (_aspects[widget.url] != a && mounted) {
        _aspects[widget.url] = a;
        widget.onAspectChanged();
      }
      info.dispose();
    },
    onError: (_, _) {
      if (mounted) setState(() => _failed = true);
    },
  );
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(ComicPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxWidth != widget.maxWidth || oldWidget.url != widget.url || oldWidget.referer != widget.referer) {
      _resolveImage(force: oldWidget.url != widget.url || oldWidget.referer != widget.referer);
    }
  }

  void _resolveImage({bool force = false}) {
    final width = math.max(1, (widget.maxWidth * MediaQuery.devicePixelRatioOf(context)).ceil());
    if (!force && width == _decodeWidth) return;
    _decodeWidth = width;
    _stream?.removeListener(_listener);
    _failed = false;
    // Chỉ giới hạn bản giải mã để vẽ. OCR và file offline vẫn dùng ảnh gốc.
    _image = ResizeImage(CachedNetworkImage(widget.url, headers: {'Referer': widget.referer}), width: width);
    _stream = _image.resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  Future<void> _retry() async {
    ImageFileCache.instance.clearFailure(widget.url);
    await _image.evict();
    if (!mounted) return;
    setState(() => _resolveImage(force: true));
  }

  @override
  Widget build(BuildContext context) {
    final (text, show) = context.select(
      (ComicTranslateCubit c) => (c.state.pages[widget.url], c.state.showTranslation),
    );
    final aspect = _aspects[widget.url] ?? text?.aspectRatio;
    final height = widget.height;
    final width = aspect != null && aspect > 0 ? math.min(widget.maxWidth, height * aspect) : widget.maxWidth;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Center(
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_failed)
                Center(
                  child: IconButton(
                    tooltip: context.l10n.retry,
                    onPressed: _retry,
                    icon: Icon(Icons.refresh, color: widget.background),
                  ),
                )
              else
                Image(
                  image: _image,
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  frameBuilder: (context, child, frame, sync) => frame == null && !sync
                      ? Center(
                          child: SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: widget.background),
                          ),
                        )
                      : child,
                ),
              if (!_failed && show && text != null && aspect != null)
                for (final b in text.bubbles)
                  if (b.translation?.isNotEmpty ?? false) _bubble(b, Size(width, height)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(ComicBubble b, Size size) {
    final rect = overlayRect(b, size);
    return Positioned.fromRect(
      rect: rect,
      child: ComicBubbleOverlay(bubble: b),
    );
  }
}

/// Vùng phủ của một khung (điểm ảnh trên màn hình): rộng hơn chữ gốc một chút
/// để che hết nét chữ; khung chữ dọc hẹp được nới ngang để chữ Việt (viết
/// ngang) không bị thu quá nhỏ.
Rect overlayRect(ComicBubble b, Size size) {
  var r = Rect.fromLTRB(
    b.box.left * size.width,
    b.box.top * size.height,
    b.box.right * size.width,
    b.box.bottom * size.height,
  );
  final pad = math.min(r.width, r.height) * 0.12 + 3;
  r = r.inflate(pad);
  if (r.width < r.height * 0.7) {
    final w = math.min(r.height * 0.8, size.width * 0.5);
    r = Rect.fromCenter(center: r.center, width: w, height: r.height);
  }
  final bounds = Offset.zero & size;
  return Rect.fromLTRB(
    math.max(bounds.left, r.left),
    math.max(bounds.top, r.top),
    math.min(bounds.right, r.right),
    math.min(bounds.bottom, r.bottom),
  );
}

/// Bản dịch phủ lên một khung chữ.
///
/// Nền quanh chữ trơn (bóng thoại): tô đặc bằng màu nền đo được, viền mềm.
/// Nền loang lổ (chữ nằm trên tranh): làm mờ phần tranh phía sau rồi phủ màu
/// nền bán trong suốt, chữ có viền tương phản để vẫn đọc rõ.
class ComicBubbleOverlay extends StatelessWidget {
  const ComicBubbleOverlay({super.key, required this.bubble});

  final ComicBubble bubble;

  @override
  Widget build(BuildContext context) {
    final fill = Color(bubble.fill);
    final ink = Color(bubble.ink);
    return LayoutBuilder(
      builder: (context, c) {
        final radius = BorderRadius.circular(math.min(c.maxWidth, c.maxHeight) * 0.3);
        final text = _FittedText(text: bubble.translation!, color: ink, outline: bubble.busy ? fill : null);
        if (!bubble.busy) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: radius,
              boxShadow: [BoxShadow(color: fill, blurRadius: 4, spreadRadius: 1)],
            ),
            child: text,
          );
        }
        Widget background(bool scrolling) => scrolling
            ? DecoratedBox(
                decoration: BoxDecoration(color: fill.withValues(alpha: 0.96), borderRadius: radius),
                child: text,
              )
            : ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: ColoredBox(color: fill.withValues(alpha: 0.78), child: text),
                ),
              );
        final scrolling = Scrollable.maybeOf(context)?.position.isScrollingNotifier;
        if (scrolling == null) return background(false);
        return ValueListenableBuilder<bool>(valueListenable: scrolling, builder: (_, moving, _) => background(moving));
      },
    );
  }
}

/// Chữ tự chọn cỡ lớn nhất vừa khung (tìm nhị phân).
class _FittedText extends StatelessWidget {
  const _FittedText({required this.text, required this.color, this.outline});

  final String text;
  final Color color;
  final Color? outline;
  static final _sizes = <(String, double, double), double>{};
  static final _spaces = RegExp(r'\s+');

  double _fit(double w, double h, TextStyle Function(double) style) {
    final key = (text, w, h);
    final cached = _sizes.remove(key);
    if (cached != null) return _sizes[key] = cached;
    final paragraph = TextPainter(textDirection: TextDirection.ltr, textAlign: TextAlign.center);
    final words = TextPainter(textDirection: TextDirection.ltr);
    // Mỗi từ một dòng: chiều rộng lớn nhất thay cho việc đo từng từ riêng.
    final lines = text.replaceAll(_spaces, '\n');
    bool fits(double size) {
      final font = style(size);
      paragraph.text = TextSpan(text: text, style: font);
      paragraph.layout(maxWidth: w);
      if (paragraph.height > h || paragraph.computeLineMetrics().any((m) => m.width > w + 0.5)) return false;
      words.text = TextSpan(text: lines, style: font);
      words.layout();
      return words.maxIntrinsicWidth <= w + 0.5;
    }

    try {
      var lo = 5.0, hi = math.min(40.0, h);
      while (hi - lo > 0.5) {
        final mid = (lo + hi) / 2;
        if (fits(mid)) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      if (_sizes.length >= 512) _sizes.remove(_sizes.keys.first);
      return _sizes[key] = lo;
    } finally {
      paragraph.dispose();
      words.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final pad = math.min(c.maxWidth, c.maxHeight) * 0.08;
        final w = math.max(1.0, c.maxWidth - pad * 2), h = math.max(1.0, c.maxHeight - pad * 2);
        // inherit: false: không lấy font serif của app (đo và vẽ phải cùng một
        // kiểu chữ, nếu không chữ vẽ ra to hơn lúc đo và tràn khung). Chữ không
        // chân đậm dễ đọc hơn trong bóng thoại.
        TextStyle style(double size) => TextStyle(
          inherit: false,
          fontSize: size,
          letterSpacing: -0.2,
          height: 1.15,
          fontWeight: FontWeight.w600,
          color: color,
          shadows: outline == null
              ? null
              : [
                  for (final o in const [Offset(1, 1), Offset(-1, -1), Offset(1, -1), Offset(-1, 1)])
                    Shadow(color: outline!, offset: o),
                ],
        );
        final size = _fit(w, h, style);
        return Padding(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: Text(text, textAlign: TextAlign.center, style: style(size), textScaler: TextScaler.noScaling),
          ),
        );
      },
    );
  }
}

/// Thanh trạng thái dịch truyện tranh (trên cùng màn đọc).
class ComicTranslateStatus extends StatelessWidget {
  const ComicTranslateStatus({super.key, required this.onRetry, required this.onTurnOff});

  final VoidCallback onRetry;
  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<ComicTranslateCubit>().state;
    if (!s.enabled || (!s.running && s.error == null)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final cubit = context.read<ComicTranslateCubit>();
    final Widget pill;
    final error = s.error;
    if (error != null) {
      pill = ReaderPill(
        error: true,
        icon: const Icon(Icons.error_outline, size: 18),
        text: '$error',
        onTap: () => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l10n.translateFailed),
            content: SelectableText('$error'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l10n.ok))],
          ),
        ),
        actions: [
          ReaderPillAction(label: l10n.retranslate, onPressed: onRetry),
          ReaderPillAction(icon: Icons.close, label: l10n.translateOff, onPressed: onTurnOff),
        ],
      );
    } else {
      final progress = s.retranslated != null
          ? l10n.comicTranslating(s.retranslated!, s.bubbleCount)
          : s.scanned < s.total
          ? l10n.comicScanning(s.scanned, s.total)
          : l10n.comicTranslating(s.translatedCount, s.bubbleCount);
      pill = ReaderPill(
        icon: const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
        text: progress,
        status: MiraiStatus(cubit.mirai, progress: progress),
        actions: [ReaderPillAction(icon: Icons.close, label: l10n.cancel, onPressed: cubit.cancel)],
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: pill),
      ),
    );
  }
}
