import '../design_system.dart';
import '../kit.dart';

/// Keeps the photograph and its facts on one continuous surface.
class RoomSurface extends StatelessWidget {
  const RoomSurface({super.key, required this.child, this.compact = false});

  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(
        compact ? AppRadii.card : AppRadii.listing,
      ),
      boxShadow: AppShadows.listing,
    ),
    child: child,
  );
}

/// Preserve the published price and de-emphasise only its billing period.
class RoomPrice extends StatelessWidget {
  const RoomPrice(this.value, {super.key, this.compact = false});
  final String value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final split = value.indexOf('/');
    final price = compact
        ? AppType.price.copyWith(fontSize: 17)
        : AppType.price;
    if (split <= 0) return Text(value, style: price);
    return Text.rich(
      TextSpan(
        text: value.substring(0, split),
        children: [
          TextSpan(
            text: value.substring(split),
            style: AppType.supporting.copyWith(
              fontSize: compact ? 12 : 14,
              fontWeight: FontWeight.w400,
              letterSpacing: -.1,
            ),
          ),
        ],
      ),
      style: price,
    );
  }
}
