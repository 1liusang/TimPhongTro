import '../kit.dart';
import '../design_system.dart';

/// The roof and check used on the Trọ Tốt sign-in screen.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 36,
    this.color = AppColors.accent,
    this.checkColor = AppColors.surface,
  });

  final double size;
  final Color color, checkColor;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _Roof(color, checkColor),
    ),
  );
}

class _Roof extends CustomPainter {
  const _Roof(this.color, this.checkColor);

  final Color color, checkColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 34, size.height / 34);
    final outline = Path()
      ..moveTo(2, 14)
      ..quadraticBezierTo(2, 12, 4, 10.5)
      ..lineTo(14, 2.8)
      ..quadraticBezierTo(17, .5, 20, 2.8)
      ..lineTo(30, 10.5)
      ..quadraticBezierTo(32, 12, 32, 14)
      ..lineTo(32, 27)
      ..quadraticBezierTo(32, 32, 27, 32)
      ..lineTo(7, 32)
      ..quadraticBezierTo(2, 32, 2, 27)
      ..close();
    canvas.drawPath(outline, Paint()..color = color);
    canvas.drawPath(
      Path()
        ..moveTo(10.5, 18.5)
        ..lineTo(15, 23)
        ..lineTo(23.5, 14),
      Paint()
        ..color = checkColor
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Roof oldDelegate) =>
      oldDelegate.color != color || oldDelegate.checkColor != checkColor;
}
