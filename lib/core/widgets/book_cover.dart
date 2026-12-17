import 'package:material_ui/material_ui.dart';

import 'cached_image.dart';
import 'paper/paper.dart';

/// Ảnh bìa truyện dán trên một tấm bìa giấy (mép cắt, bóng nâu); khi không có
/// ảnh thì là tờ bìa in mây với một dải son ở gáy.
class BookCover extends StatelessWidget {
  const BookCover({super.key, this.url, this.width = 56, this.height = 80});

  final String? url;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final seed = (url?.hashCode ?? 0) & 0xff;
    final placeholder = _PlaceholderCover(width: width, height: height);
    final u = url;
    final uri = u == null ? null : Uri.tryParse(u);
    // Giải mã đúng cỡ hiển thị: ảnh bìa gốc thường lớn hơn nhiều.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = width.isFinite ? (width * dpr).round() : null;
    final image = u == null
        ? placeholder
        : Image(
            image: ResizeImage.resizeIfNeeded(
              cacheWidth,
              null,
              // Lưu về máy: mỗi ảnh chỉ tải từ server một lần.
              CachedNetworkImage(
                u,
                // Nhiều trang chặn ảnh nếu thiếu Referer.
                headers: uri == null ? null : {'Referer': '${uri.scheme}://${uri.host}/'},
              ),
            ),
            width: width,
            height: height,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
          );
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        foregroundPainter: PaperSurfacePainter(
          // Chỉ vẽ mép cắt & viền sáng lên trên ảnh: mặt trong suốt.
          style: PaperStyle.frame,
          colors: context.paper,
          shadows: false,
          seed: seed,
          radius: 3,
          wobble: 0.3,
        ),
        painter: PaperSurfacePainter(
          style: PaperStyle.sunken,
          colors: context.paper,
          lift: width > 60 ? 1 : 0.5,
          seed: seed,
          radius: 3,
          wobble: 0.3,
        ),
        child: ClipPath(clipper: _CutClipper(seed), child: image),
      ),
    );
  }
}

class _CutClipper extends CustomClipper<Path> {
  const _CutClipper(this.seed);

  final int seed;

  @override
  Path getClip(Size size) => PaperCut.path(size, seed: seed, radius: 3, wobble: 0.3);

  @override
  bool shouldReclip(_CutClipper old) => old.seed != seed;
}

class _PlaceholderCover extends StatelessWidget {
  const _PlaceholderCover({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    color: context.paper.pageDeep,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: width * 0.12,
          child: ColoredBox(color: context.paper.cinnabar),
        ),
        Center(child: CloudScroll(width: width * 0.62)),
      ],
    ),
  );
}
