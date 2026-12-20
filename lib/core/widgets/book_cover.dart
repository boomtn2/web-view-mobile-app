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
    final cacheWidth = width.isFinite ? (width * dpr).ceil().clamp(1, 1024) : null;
    final cacheHeight = height.isFinite ? (height * dpr).ceil().clamp(1, 1536) : null;
    final image = u == null
        ? placeholder
        : Image(
            image: ResizeImage.resizeIfNeeded(
              cacheWidth,
              null,
              // Lưu về máy: mỗi ảnh chỉ tải từ server một lần.
              CachedNetworkImage(
                u,
                coverSize: cacheWidth != null && cacheHeight != null ? (cacheWidth, cacheHeight) : null,
                // Nhiều trang chặn ảnh nếu thiếu Referer.
                headers: uri == null ? null : {'Referer': '${uri.scheme}://${uri.host}/'},
              ),
            ),
            width: width,
            height: height,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
            frameBuilder: (_, child, frame, _) => frame == null ? placeholder : child,
            errorBuilder: (_, _, _) => placeholder,
          );
    return SizedBox(
      width: width,
      height: height,
      child: PaperSurface(
        style: PaperStyle.frame,
        seed: seed,
        radius: 3,
        child: ClipRRect(borderRadius: BorderRadius.circular(3), child: image),
      ),
    );
  }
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
