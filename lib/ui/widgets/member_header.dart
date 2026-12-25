import '../design_system.dart';
import '../kit.dart';
import 'profile_avatar.dart';

class MemberHeader extends StatelessWidget {
  const MemberHeader({
    super.key,
    required this.name,
    required this.phone,
    required this.avatar,
    this.onEdit,
  });
  final String name, phone, avatar;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => AppPanel(
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        const Positioned(
          left: 0,
          top: 0,
          right: 0,
          height: 78,
          child: ExcludeSemantics(child: CustomPaint(painter: _Hillside())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 37, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.surface,
                      ),
                      child: ProfileAvatar(
                        data: avatar,
                        name: name,
                        radius: 37,
                      ),
                    ),
                  ),
                  if (onEdit != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 42),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: AppTextButton.icon(
                            onPressed: onEdit,
                            icon: const Icon(
                              CupertinoIcons.square_pencil,
                              size: 18,
                            ),
                            label: const Text('Sửa hồ sơ'),
                            style: AppTextButton.styleFrom(
                              foregroundColor: AppColors.accent,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Text(
                name,
                style: AppType.sectionTitle.copyWith(
                  fontSize: 22,
                  letterSpacing: -.55,
                ),
              ),
              if (phone.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.phone,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        phone,
                        style: AppType.body.copyWith(color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// A small, decorative skyline with the roof angles of the app mark.
class _Hillside extends CustomPainter {
  const _Hillside();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    canvas.drawRect(Offset.zero & size, paint..color = AppColors.header);
    canvas.save();
    canvas.translate(size.width, size.height);
    final scale = (size.width / 306).clamp(.65, 1.0);
    canvas.scale(scale);
    canvas.drawCircle(
      const Offset(-64, -52),
      17,
      paint..color = AppColors.warmDetail,
    );
    final left = -size.width / scale;
    canvas.drawPath(
      Path()
        ..moveTo(left, 0)
        ..lineTo(left, -17)
        ..cubicTo(left * .65, -63, -153, -4, -76, -33)
        ..quadraticBezierTo(-32, -51, 0, -42)
        ..lineTo(0, 0)
        ..close(),
      paint..color = AppColors.mintDetail.withValues(alpha: .38),
    );
    canvas.drawPath(
      Path()
        ..moveTo(left, 0)
        ..lineTo(left, -9)
        ..cubicTo(left * .66, -34, -116, -2, -12, -31)
        ..lineTo(0, -34)
        ..lineTo(0, 0)
        ..close(),
      paint..color = AppColors.mintDetail,
    );

    void pine(double x, double h) {
      canvas.drawPath(
        Path()
          ..moveTo(x, -h)
          ..lineTo(x + h * .15, -h * .57)
          ..lineTo(x + h * .08, -h * .57)
          ..lineTo(x + h * .23, -h * .18)
          ..lineTo(x + 1, -h * .18)
          ..lineTo(x + 1, 0)
          ..lineTo(x - 1, 0)
          ..lineTo(x - 1, -h * .18)
          ..lineTo(x - h * .23, -h * .18)
          ..lineTo(x - h * .08, -h * .57)
          ..lineTo(x - h * .15, -h * .57)
          ..close(),
        paint..color = AppColors.accent,
      );
    }

    void roof(double x, double w, double h, Color color) {
      final top = -h - w * .35;
      canvas.drawPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(x, -h)
          ..lineTo(x + w / 2, top)
          ..lineTo(x + w, -h)
          ..lineTo(x + w, 0)
          ..close(),
        paint..color = AppColors.surface,
      );
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, -h)
          ..lineTo(x + w / 2, top - 2)
          ..lineTo(x + w + 3, -h)
          ..lineTo(x + w + 1, -h + 3)
          ..lineTo(x + w / 2, top + 3)
          ..lineTo(x - 1, -h + 3)
          ..close(),
        paint..color = color,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + w * .4, -h * .58, w * .2, h * .68),
          const Radius.circular(1.5),
        ),
        paint..color = color,
      );
      for (final dx in [.13, .72]) {
        canvas.drawRect(
          Rect.fromLTWH(x + w * dx, -h * .6, w * .14, h * .23),
          paint..color = AppColors.warmDetail,
        );
      }
    }

    pine(-178, 31);
    pine(-161, 44);
    pine(-23, 50);
    pine(-8, 35);
    roof(-141, 38, 22, AppColors.accent);
    roof(-104, 50, 32, AppColors.accentStrong);
    roof(-67, 32, 17, AppColors.accent);
    canvas.drawPath(
      Path()
        ..moveTo(left, 0)
        ..quadraticBezierTo(-202, -13, -112, -5)
        ..quadraticBezierTo(-52, 1, 0, -12)
        ..lineTo(0, 0)
        ..close(),
      paint..color = AppColors.accentStrong,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Hillside oldDelegate) => false;
}
