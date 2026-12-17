import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/menu/data/product_options.dart';

/// Takeaway-cup illustration, drawn in code so it stays sharp at any size.
///
/// The cup scales with the chosen size option. The art only knows three shapes,
/// so [CupSize.fromCode] maps whatever the admin defined onto one of them and
/// falls back to medium for anything unrecognised.
class CupIcon extends StatelessWidget {
  const CupIcon({super.key, required this.size, required this.selected});

  final CupSize size;
  final bool selected;

  static const _baseHeight = 26.0;

  double get _height => _baseHeight * size.scale;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? context.customerPrimary
        : context.customerOnSurfaceVariant;
    return CustomPaint(
      size: Size((_height * 0.72), _height),
      painter: _CupPainter(color: color),
    );
  }
}

class _CupPainter extends CustomPainter {
  const _CupPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bodyPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fillPaint = Paint()
      ..color = color.withValues(alpha: AppOpacity.statusSurface)
      ..style = PaintingStyle.fill;

    // Lid.
    final lidHeight = h * 0.14;
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.06, 0, w * 0.88, lidHeight),
      Radius.circular(AppRadius.r2),
    );
    canvas.drawRRect(lid, fillPaint);
    canvas.drawRRect(lid, bodyPaint);

    // Body (tapered: wider on top).
    final topY = lidHeight * 0.9;
    final body = Path()
      ..moveTo(w * 0.12, topY)
      ..lineTo(w * 0.28, h)
      ..lineTo(w * 0.72, h)
      ..lineTo(w * 0.88, topY)
      ..close();
    canvas.drawPath(body, fillPaint);
    canvas.drawPath(body, bodyPaint);

    // Sleeve band.
    final sleeveTop = topY + (h - topY) * 0.38;
    final sleeveBottom = topY + (h - topY) * 0.62;
    final leftTop = _lerp(w * 0.12, w * 0.28, 0.38);
    final leftBottom = _lerp(w * 0.12, w * 0.28, 0.62);
    final rightTop = _lerp(w * 0.88, w * 0.72, 0.38);
    final rightBottom = _lerp(w * 0.88, w * 0.72, 0.62);
    final sleeve = Path()
      ..moveTo(leftTop, sleeveTop)
      ..lineTo(leftBottom, sleeveBottom)
      ..lineTo(rightBottom, sleeveBottom)
      ..lineTo(rightTop, sleeveTop)
      ..close();
    final sleevePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(sleeve, sleevePaint);
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(covariant _CupPainter oldDelegate) =>
      oldDelegate.color != color;
}
