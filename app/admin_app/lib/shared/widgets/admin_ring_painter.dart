import 'dart:math' as math;

import 'package:admin_app/core/theme/app_color.dart';
import 'package:material_ui/material_ui.dart';

/// يرسم قوسًا من رأس الدائرة معقَّمًا حتى [fraction] فوق مسار كامل.
///
/// القوس يبدأ من أعلى لا من يمين: النسبة تُقرأ كعقرب ساعة، ومبدأٌ عند الثلاث
/// يقرأه الأدمن نصفًا ثم يتردّد. والمسار الكامل يُرسم أولًا حتى يبقى للعين ما
/// تقارن به القوس. القوس نفسه له رأس مستدير وتدرّج من فاتح إلى لونه، وطرفه
/// يحمل مقبضًا صغيرًا يدلّ على موضع النسبة الآن، ووهجٌ خفيف تحته.
class AdminRingPainter extends CustomPainter {
  const AdminRingPainter({
    required this.fraction,
    required this.strokeWidth,
    required this.trackColor,
    required this.fillColor,
  });

  final double fraction;
  final double strokeWidth;
  final Color trackColor;
  final Color fillColor;

  static const double _start = -math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = trackColor,
    );
    if (fraction <= 0) return;

    final end = _start + math.pi * 2 * fraction;

    // الوهج يُرسم قبل القوس فيظهر تحته فقط، كظلٍّ من لونه لا كطبقة فوقه.
    canvas.drawArc(
      rect,
      _start,
      end - _start,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 6
        ..strokeCap = StrokeCap.round
        ..color = fillColor.withValues(alpha: .22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final lighter = Color.lerp(fillColor, AppColor.whiteColor, .4)!;
    canvas.drawArc(
      rect,
      _start,
      end - _start,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: _start,
          endAngle: math.max(end, _start + .01),
          colors: [lighter, fillColor],
        ).createShader(rect),
    );

    _drawKnob(canvas, center, radius, end);
  }

  /// مقبض أبيض بحلقة من لون القوس عند طرفه: يُقرأ موضع النسبة قبل أن يُقرأ الرقم.
  void _drawKnob(Canvas canvas, Offset center, double radius, double angle) {
    final tip = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    final knob = strokeWidth * .62;
    canvas.drawCircle(
      tip + const Offset(0, 1),
      knob,
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(tip, knob, Paint()..color = AppColor.whiteColor);
    canvas.drawCircle(
      tip,
      knob - 1.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = fillColor,
    );
  }

  @override
  bool shouldRepaint(AdminRingPainter old) =>
      old.fraction != fraction ||
      old.strokeWidth != strokeWidth ||
      old.trackColor != trackColor ||
      old.fillColor != fillColor;
}
