import '../design_system.dart';
import '../kit.dart';

/// Small, two-tone drawings for the mobile room catalogue.
class RoomTypeIcon extends StatelessWidget {
  const RoomTypeIcon(this.type, {super.key, this.selected = false});
  final String type;
  final bool selected;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size.square(32),
      painter: _RoomTypePainter(type, selected),
    ),
  );
}

class _RoomTypePainter extends CustomPainter {
  const _RoomTypePainter(this.type, this.selected);
  final String type;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final line = Paint()
      ..color = selected ? AppColors.accentStrong : AppColors.text
      ..strokeWidth = 1.65
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();
    void rect(
      double left,
      double top,
      double right,
      double bottom, {
      Color color = AppColors.surface,
      double radius = 2,
    }) {
      final box = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, top, right, bottom),
        Radius.circular(radius),
      );
      canvas.drawRRect(box, fill..color = color);
      canvas.drawRRect(box, line);
    }

    void stroke(double x, double y, double x2, double y2) =>
        canvas.drawLine(Offset(x, y), Offset(x2, y2), line);

    switch (type) {
      case 'Tất cả':
        rect(3, 4, 13.5, 14.5, color: AppColors.mintDetail, radius: 3);
        canvas.drawCircle(
          const Offset(23, 9),
          5.3,
          fill..color = AppColors.warmDetail,
        );
        canvas.drawCircle(const Offset(23, 9), 5.3, line);
        rect(3, 19, 13.5, 28, radius: 3);
        rect(18, 18, 28.5, 28, color: AppColors.coolDetail, radius: 3);
      case 'Cho thuê':
        final house = Path()
          ..moveTo(5, 14)
          ..lineTo(16, 5)
          ..lineTo(27, 14)
          ..lineTo(27, 25)
          ..quadraticBezierTo(27, 28, 24, 28)
          ..lineTo(8, 28)
          ..quadraticBezierTo(5, 28, 5, 25)
          ..close();
        canvas.drawPath(house, fill..color = AppColors.warmDetail);
        canvas.drawPath(house, line);
        stroke(2, 16, 16, 4);
        stroke(16, 4, 30, 16);
        rect(12.5, 17, 19.5, 28, radius: 1);
      case 'Phòng trọ':
        rect(6, 4, 26, 28);
        final door = Path()
          ..moveTo(7, 4)
          ..lineTo(21, 7)
          ..lineTo(21, 29)
          ..lineTo(7, 27)
          ..close();
        canvas.drawPath(door, fill..color = AppColors.mintDetail);
        canvas.drawPath(door, line);
        stroke(3, 28, 7, 28);
        stroke(21, 28, 29, 28);
        canvas.drawCircle(
          const Offset(17.3, 17.4),
          1.25,
          fill..color = line.color,
        );
      case 'Căn hộ mini':
        rect(4, 11, 15, 28, color: AppColors.coolDetail);
        rect(13, 3, 27, 28);
        for (final y in [7.0, 12.0, 17.0]) {
          stroke(17, y, 17, y + 1.6);
          stroke(22.5, y, 22.5, y + 1.6);
        }
        stroke(8.5, 15, 8.5, 17);
        stroke(8.5, 21, 8.5, 23);
        rect(17.5, 22, 22.5, 28, color: AppColors.coolDetail, radius: .5);
        stroke(2, 28, 29, 28);
      case 'Ký túc xá tư nhân':
      case 'Ký túc xá':
        for (final y in [9.0, 21.0]) {
          rect(4, y - 3, 12, y + 1, radius: 1.8);
          rect(4, y, 28, y + 4, color: AppColors.lilacDetail, radius: 1);
        }
        stroke(4, 4, 4, 28);
        stroke(28, 4, 28, 28);
        stroke(21, 11, 21, 28);
        stroke(21, 17, 28, 17);
      case 'Ở ghép':
        canvas.drawCircle(
          const Offset(21.5, 10),
          4.5,
          fill..color = AppColors.warmDetail,
        );
        canvas.drawCircle(const Offset(21.5, 10), 4.5, line);
        rect(14, 17, 29, 26, color: AppColors.warmDetail, radius: 5);
        canvas.drawCircle(
          const Offset(11, 9),
          5.4,
          fill..color = AppColors.mintDetail,
        );
        canvas.drawCircle(const Offset(11, 9), 5.4, line);
        rect(2, 17, 20, 28, color: AppColors.mintDetail, radius: 6);
      default:
        rect(4, 5, 28, 27, color: AppColors.mintDetail, radius: 4);
        stroke(4, 15, 21, 15);
        stroke(14, 5, 14, 15);
        stroke(21, 22, 21, 27);
    }
  }

  @override
  bool shouldRepaint(_RoomTypePainter old) =>
      type != old.type || selected != old.selected;
}
