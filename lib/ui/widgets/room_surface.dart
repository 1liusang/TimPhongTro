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
