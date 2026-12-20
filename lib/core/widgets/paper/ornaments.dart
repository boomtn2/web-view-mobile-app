import 'package:material_ui/material_ui.dart';

import '../../theme/paper_palette.dart';
import 'paper_surface.dart';

/// Mây lành (祥云) cắt giấy hai lớp, có nét cuộn mây bên trong.
class CloudScroll extends StatelessWidget {
  const CloudScroll({super.key, this.width = 64, this.flip = false});
  final double width;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    final cloud = Image(
      image: paperAsset(context, 'cloud'),
      width: width,
      height: width * 0.62,
      excludeFromSemantics: true,
    );
    return flip ? Transform.flip(flipX: true, child: cloud) : cloud;
  }
}

/// Dải hồi văn lặp ngang, giữ nguyên tỉ lệ từng móc.
class FretBand extends StatelessWidget {
  const FretBand({super.key, this.height = 9});
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(image: paperAsset(context, 'fret'), fit: BoxFit.fitHeight, repeat: ImageRepeat.repeatX),
      ),
    ),
  );
}

/// Triện son kiểu bạch văn: chữ kem trên khối son, mép hơi sứt, mực ăn không đều.
class SealStamp extends StatelessWidget {
  const SealStamp(this.text, {super.key, this.size = 30, this.jade = false, this.angle = -0.06});

  final String text;
  final double size;
  final bool jade;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(image: paperAsset(context, jade ? 'seal_jade' : 'seal', scale: 3), fit: BoxFit.fill),
        ),
        child: Center(
          child: ExcludeSemantics(
            child: Text(
              text,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: context.paper.core.withValues(alpha: 0.92),
                fontSize: size * (text.length > 1 ? 0.36 : 0.6),
                fontFamily: Paper.serif,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class InkRule extends StatelessWidget {
  const InkRule({super.key, this.indent = 0});
  final double indent;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: indent, vertical: 6),
    child: Image(
      image: paperAsset(context, 'rule'),
      height: 3,
      width: double.infinity,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
    ),
  );
}
