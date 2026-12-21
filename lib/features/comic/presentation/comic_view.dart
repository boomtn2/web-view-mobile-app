import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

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

class ComicReaderViewState extends State<ComicReaderView> {
  final ScrollController _controller = ScrollController();
  double _fraction = 0;

  @override
  void initState() {
    super.initState();
    _fraction = widget.initialFraction;
    _controller.addListener(_onScroll);
    if (widget.initialFraction > 0) {
      // Ảnh tải dần làm chiều cao đổi: nhảy lại vài lần cho tới khi ổn định.
      var tries = 0;
      void jump(Duration _) {
        if (!mounted || !_controller.hasClients) return;
        final max = _controller.position.maxScrollExtent;
        _controller.jumpTo((widget.initialFraction * max).clamp(0, max));
        if (++tries < 6) Future.delayed(const Duration(milliseconds: 300), () => jump(Duration.zero));
      }

      WidgetsBinding.instance.addPostFrameCallback(jump);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _controller.position;
    final f = p.maxScrollExtent <= 0 ? 1.0 : (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
    if ((f - _fraction).abs() > 0.002) {
      _fraction = f;
      widget.onProgress(f);
    }
  }

  void jumpToFraction(double f) {
    if (!_controller.hasClients) return;
    _controller.jumpTo(f.clamp(0.0, 1.0) * _controller.position.maxScrollExtent);
  }

  /// Cuộn một màn hình (chạm hai đầu màn hình).
  void scrollPage(int dir) {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    final target = (p.pixels + dir * p.viewportDimension * 0.85).clamp(0.0, p.maxScrollExtent);
    _controller.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final secondary = widget.theme.secondaryText;
    return LayoutBuilder(
      builder: (context, c) {
        final viewportHeight = math.max(1.0, c.maxHeight - widget.padding.vertical);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (d) => widget.onTap(tapZoneFor(d.localPosition, c.biggest, vertical: true)),
          // Nhấn giữ: xem ảnh gốc, thả tay thì hiện lại bản dịch.
          onLongPressStart: (_) => context.read<ComicTranslateCubit>().setShowOriginal(true),
          onLongPressEnd: (_) => context.read<ComicTranslateCubit>().setShowOriginal(false),
          onLongPressCancel: () => context.read<ComicTranslateCubit>().setShowOriginal(false),
          child: ListView.builder(
            controller: _controller,
            padding: EdgeInsets.only(top: widget.padding.top, bottom: widget.padding.bottom),
            // Tải trước khoảng hai màn hình ảnh phía dưới.
            scrollCacheExtent: ScrollCacheExtent.pixels(c.maxHeight * 2),
            itemCount: images.length + 2,
            itemBuilder: (context, i) {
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
                imageMode: widget.imageMode,
                imageScale: widget.imageScale,
                viewportHeight: viewportHeight,
              );
            },
          ),
        );
      },
    );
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
    required this.imageMode,
    required this.imageScale,
    required this.viewportHeight,
  });

  final String url;
  final String referer;
  final Color background;
  final ComicImageMode imageMode;
  final double imageScale;
  final double viewportHeight;

  @override
  State<ComicPageView> createState() => _ComicPageViewState();
}

class _ComicPageViewState extends State<ComicPageView> {
  late final ImageProvider _image = CachedNetworkImage(widget.url, headers: {'Referer': widget.referer});
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      final a = info.image.width / info.image.height;
      if (_aspects[widget.url] != a && mounted) setState(() => _aspects[widget.url] = a);
    },
    onError: (_, _) {
      if (mounted) setState(() => _failed = true);
    },
  );
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream?.removeListener(_listener);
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
    setState(() => _failed = false);
    didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    final (text, show) = context.select(
      (ComicTranslateCubit c) => (c.state.pages[widget.url], c.state.showTranslation),
    );
    final aspect = _aspects[widget.url] ?? text?.aspectRatio;
    final ratio = aspect ?? 0.75;
    final maxWidth = MediaQuery.sizeOf(context).width;
    final width = widget.imageMode == ComicImageMode.fitPage
        ? math.min(maxWidth * widget.imageScale, widget.viewportHeight * ratio)
        : maxWidth * widget.imageScale;
    final height = width / ratio;
    return SizedBox(
      width: maxWidth,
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
        return ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: ColoredBox(color: fill.withValues(alpha: 0.78), child: text),
          ),
        );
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
        bool fits(double size) {
          final tp = TextPainter(
            text: TextSpan(text: text, style: style(size)),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
          )..layout(maxWidth: w);
          final ok = tp.height <= h && tp.computeLineMetrics().every((m) => m.width <= w + 0.5) && !_breaksWord(tp, w);
          tp.dispose();
          return ok;
        }

        var lo = 5.0, hi = math.min(40.0, h);
        if (!fits(lo)) hi = lo;
        while (hi - lo > 0.5) {
          final mid = (lo + hi) / 2;
          if (fits(mid)) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        return Padding(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: Text(text, textAlign: TextAlign.center, style: style(lo), textScaler: TextScaler.noScaling),
          ),
        );
      },
    );
  }

  /// Một từ dài hơn bề ngang bị bẻ giữa chừng: coi như không vừa.
  bool _breaksWord(TextPainter tp, double w) {
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final p = TextPainter(
        text: TextSpan(text: word, style: tp.text!.style),
        textDirection: TextDirection.ltr,
      )..layout();
      final over = p.width > w + 0.5;
      p.dispose();
      if (over) return true;
    }
    return false;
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
