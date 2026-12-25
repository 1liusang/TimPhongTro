import 'dart:ui';

import '../kit.dart';
import '../design_system.dart';

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding,
    this.margin,
    this.onTap,
    this.tint = AppPalette.white,
    this.opacity = .84,
    this.shadows = AppShadows.card,
  });
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding, margin;
  final VoidCallback? onTap;
  final Color tint;
  final double opacity;
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final opaque = media.highContrast || media.accessibleNavigation;
    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: opaque ? 1 : opacity),
        gradient: opaque
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withValues(alpha: (opacity + .08).clamp(0.0, 1.0)),
                  tint.withValues(alpha: opacity),
                ],
              ),
      ),
      child: onTap == null ? content : AppTap(onTap: onTap, child: content),
    );
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: opaque
            ? surface
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: surface,
              ),
      ),
    );
  }
}
