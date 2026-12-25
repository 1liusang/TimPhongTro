/// Trọ Tốt's mobile controls. Built on Flutter widgets and Cupertino editing /
/// navigation primitives; no Material widgets, theme, ink or icon font.
library;

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'design_system.dart';

export 'package:flutter/cupertino.dart';

export 'kit_icons.dart';

abstract final class AppPalette {
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF0A2029);
  static const black54 = Color(0x8A0A2029);
  static const white70 = Color(0xB3FFFFFF);
  static const white24 = Color(0x3DFFFFFF);
  static const transparent = Color(0x00000000);
  static const grey = AppColors.muted;
  static const blue = AppColors.position;
  static const brown = AppColors.warning;
  static const redAccent = AppColors.danger;
}

class AppTheme {
  const AppTheme();
  static AppTheme of(BuildContext context) => const AppTheme();
  AppTextStyles get textTheme => const AppTextStyles();
  AppColorRoles get colorScheme => const AppColorRoles();
}

class AppTextStyles {
  const AppTextStyles();
  TextStyle get titleLarge => const TextStyle(
    fontSize: 22,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -.6,
    color: AppColors.text,
  );
  TextStyle get titleMedium => const TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
  TextStyle get headlineSmall => const TextStyle(
    fontSize: 27,
    height: 1.22,
    fontWeight: FontWeight.w700,
    letterSpacing: -.8,
    color: AppColors.text,
  );
  TextStyle get headlineMedium => headlineSmall.copyWith(fontSize: 32);
  TextStyle get bodySmall =>
      const TextStyle(fontSize: 13, color: AppColors.muted);
}

class AppColorRoles {
  const AppColorRoles();
  Color get primary => AppColors.accent;
  Color get error => AppColors.danger;
  Color get primaryContainer => AppColors.selectedSurface;
  Color get onPrimaryContainer => AppColors.text;
}

class AppScreenTitle extends StatelessWidget {
  const AppScreenTitle(this.title, {super.key, this.description});
  final String title;
  final String? description;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(header: true, child: Text(title, style: AppType.pageTitle)),
      if (description != null) ...[
        const SizedBox(height: 8),
        Text(description!, style: AppType.supporting),
      ],
    ],
  );
}

class AppSection extends StatelessWidget {
  const AppSection({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => AppCard(
    margin: const EdgeInsets.only(bottom: AppLayout.sectionGap),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.sectionTitle),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.selectedSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppColors.text),
          ),
          const SizedBox(height: 20),
          Text(title, style: AppType.sectionTitle),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(message!, style: AppType.supporting),
          ],
          if (action != null) ...[
            const SizedBox(height: 22),
            SizedBox(width: double.infinity, child: action!),
          ],
        ],
      ),
    ),
  );
}

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.appBar,
    this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.statusBarBackground,
    this.extendBody = false,
    this.resizeToAvoidBottomInset = true,
  });
  final Widget? appBar, body, bottomNavigationBar, floatingActionButton;
  final Color? backgroundColor, statusBarBackground;
  final bool extendBody, resizeToAvoidBottomInset;
  @override
  Widget build(BuildContext context) {
    final inset = resizeToAvoidBottomInset
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final floatingNavigation = extendBody && bottomNavigationBar != null;
    final media = MediaQuery.of(context);
    final pageBody = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(
          top: appBar == null ? media.padding.top : 0,
          bottom:
              media.padding.bottom +
              (floatingNavigation && inset == 0
                  ? AppLayout.navigationClearance
                  : 0),
        ),
      ),
      child: SafeArea(
        top: appBar == null,
        bottom: !floatingNavigation && bottomNavigationBar == null,
        child: body ?? const SizedBox(),
      ),
    );
    final darkSurface =
        (backgroundColor ?? AppColors.background).computeLuminance() < .3;
    final darkStatus = statusBarBackground == null
        ? darkSurface
        : statusBarBackground!.computeLuminance() < .3;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: AppPalette.transparent,
        statusBarIconBrightness: darkStatus
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: darkStatus ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: backgroundColor ?? AppColors.background,
        systemNavigationBarIconBrightness: darkSurface
            ? Brightness.light
            : Brightness.dark,
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'BeVietnam',
          fontSize: 15,
          height: 1.4,
          color: AppColors.text,
        ),
        child: IconTheme(
          data: const IconThemeData(size: 22, color: AppColors.text),
          child: ColoredBox(
            color: backgroundColor ?? AppColors.background,
            child: Padding(
              padding: EdgeInsets.only(bottom: inset),
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: resizeToAvoidBottomInset,
                child: Column(
                  children: [
                    ?appBar,
                    Expanded(
                      child: Stack(
                        children: [
                          if (statusBarBackground != null && appBar == null)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: media.padding.top,
                              child: ColoredBox(color: statusBarBackground!),
                            ),
                          Positioned.fill(child: pageBody),
                          if (floatingActionButton != null)
                            Positioned(
                              right: 20,
                              bottom:
                                  20 +
                                  (bottomNavigationBar == null
                                      ? MediaQuery.paddingOf(context).bottom
                                      : 0),
                              child: floatingActionButton!,
                            ),
                          if (floatingNavigation && inset == 0)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: bottomNavigationBar!,
                            ),
                        ],
                      ),
                    ),
                    if (!floatingNavigation) ?bottomNavigationBar,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation = 0,
    this.scrolledUnderElevation = 0,
    this.automaticallyImplyLeading = true,
    this.centerTitle = false,
  });
  final Widget? title, leading;
  final List<Widget>? actions;
  final Color? backgroundColor, foregroundColor;
  final double elevation, scrolledUnderElevation;
  final bool automaticallyImplyLeading, centerTitle;
  @override
  Widget build(BuildContext context) {
    if (actions?.isNotEmpty == true &&
        MediaQuery.textScalerOf(context).scale(14) > 21) {
      return ColoredBox(
        color: backgroundColor ?? AppColors.background,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppHeader(
              title: title,
              leading: leading,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              automaticallyImplyLeading: automaticallyImplyLeading,
              centerTitle: centerTitle,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(spacing: 8, runSpacing: 8, children: actions!),
              ),
            ),
          ],
        ),
      );
    }
    return ColoredBox(
      color: backgroundColor ?? AppColors.background,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 14, 9),
          child: Row(
            children: [
              if (leading != null)
                leading!
              else if (automaticallyImplyLeading && Navigator.canPop(context))
                AppIconButton(
                  tooltip: 'Quay lại',
                  style: AppButtonStyle(
                    backgroundColor: AppPalette.transparent,
                    foregroundColor: foregroundColor ?? AppColors.text,
                  ),
                  icon: const Icon(CupertinoIcons.arrow_left, size: 23),
                  onPressed: () => Navigator.maybePop(context),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'BeVietnam',
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: foregroundColor ?? AppColors.text,
                    letterSpacing: -.4,
                  ),
                  child: title ?? const SizedBox(),
                ),
              ),
              ...?actions,
            ],
          ),
        ),
      ),
    );
  }
}

class AppButtonStyle {
  const AppButtonStyle({
    this.backgroundColor,
    this.foregroundColor,
    this.padding,
    this.minimumSize,
    this.shape,
  });
  final Color? backgroundColor, foregroundColor;
  final EdgeInsetsGeometry? padding;
  final Size? minimumSize;
  final AppShape? shape;
}

class AppShape {
  const AppShape({
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.side = BorderSide.none,
  });
  final BorderRadiusGeometry borderRadius;
  final BorderSide side;
}

/// Shared press/focus feedback without ink, splash or ripple.
class AppTap extends StatefulWidget {
  const AppTap({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.label,
  });
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final String? label;
  @override
  State<AppTap> createState() => _AppTapState();
}

class _AppTapState extends State<AppTap> {
  bool pressed = false, focused = false;
  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    button: widget.onTap != null,
    child: FocusableActionDetector(
      enabled: widget.onTap != null,
      mouseCursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onShowFocusHighlight: (value) => setState(() => focused = value),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: widget.onTap == null
            ? null
            : (_) => setState(() => pressed = true),
        onTapUp: (_) => setState(() => pressed = false),
        onTapCancel: () => setState(() => pressed = false),
        child: AnimatedScale(
          scale: pressed && !MediaQuery.disableAnimationsOf(context) ? .975 : 1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius ?? BorderRadius.circular(20),
              border: focused
                  ? Border.all(color: AppColors.text, width: 2)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

enum AppButtonKind { primary, outline, quiet }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    this.onPressed,
    this.child,
    this.icon,
    this.style,
    this.kind = AppButtonKind.primary,
  });
  const AppButton.icon({
    super.key,
    this.onPressed,
    required Widget label,
    this.icon,
    this.style,
    this.kind = AppButtonKind.primary,
  }) : child = label;
  final VoidCallback? onPressed;
  final Widget? child, icon;
  final AppButtonStyle? style;
  final AppButtonKind kind;
  static AppButtonStyle styleFrom({
    Color? backgroundColor,
    Color? foregroundColor,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    AppShape? shape,
    double? elevation,
    BorderSide? side,
  }) => AppButtonStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    padding: padding,
    minimumSize: minimumSize,
    shape: shape,
  );
  @override
  Widget build(BuildContext context) {
    final primary = kind == AppButtonKind.primary;
    final bg =
        style?.backgroundColor ??
        (primary
            ? AppColors.accent
            : kind == AppButtonKind.outline
            ? AppColors.surface
            : AppPalette.transparent);
    final fg =
        style?.foregroundColor ?? (primary ? AppPalette.white : AppColors.text);
    return AppTap(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: AnimatedOpacity(
        opacity: onPressed == null ? .55 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        child: Container(
          constraints: BoxConstraints(
            minHeight: 48,
            minWidth: style?.minimumSize?.width ?? 48,
          ),
          padding:
              style?.padding ??
              const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.button),

            border: kind == AppButtonKind.outline
                ? Border.all(color: AppColors.border)
                : null,
          ),
          child: DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'BeVietnam',
              color: fg,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            child: IconTheme(
              data: IconThemeData(color: fg, size: 20),
              child: icon == null
                  ? Center(widthFactor: 1, heightFactor: 1, child: child)
                  : MediaQuery.textScalerOf(context).scale(14) > 21
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon!,
                        const SizedBox(height: 6),
                        child ?? const SizedBox(),
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        icon!,
                        const SizedBox(width: 8),
                        Flexible(child: child ?? const SizedBox()),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppOutlineButton extends AppButton {
  const AppOutlineButton({super.key, super.onPressed, super.child, super.style})
    : super(kind: AppButtonKind.outline);
  const AppOutlineButton.icon({
    super.key,
    super.onPressed,
    required super.label,
    super.icon,
    super.style,
  }) : super.icon(kind: AppButtonKind.outline);
  static AppButtonStyle styleFrom({
    Color? backgroundColor,
    Color? foregroundColor,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    AppShape? shape,
    double? elevation,
    BorderSide? side,
  }) => AppButton.styleFrom(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    padding: padding,
    minimumSize: minimumSize,
    shape: shape,
  );
}

class AppTextButton extends AppButton {
  const AppTextButton({super.key, super.onPressed, super.child, super.style})
    : super(kind: AppButtonKind.quiet);
  const AppTextButton.icon({
    super.key,
    super.onPressed,
    required super.label,
    super.icon,
    super.style,
  }) : super.icon(kind: AppButtonKind.quiet);
  static AppButtonStyle styleFrom({
    Color? backgroundColor,
    Color? foregroundColor,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    AppShape? shape,
    double? elevation,
  }) => AppButton.styleFrom(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    padding: padding,
    minimumSize: minimumSize,
    shape: shape,
  );
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.iconSize,
  });
  const AppIconButton.filledTonal({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.iconSize,
  });
  const AppIconButton.filled({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.iconSize,
  });
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final AppButtonStyle? style;
  final Color? color;
  final double? iconSize;
  static AppButtonStyle styleFrom({
    Color? backgroundColor,
    Color? foregroundColor,
    Size? minimumSize,
  }) => AppButtonStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    minimumSize: minimumSize,
  );
  @override
  Widget build(BuildContext context) => AppHint(
    message: tooltip ?? '',
    child: AppTap(
      onTap: onPressed,
      label: tooltip,
      borderRadius: BorderRadius.circular(15),
      child: Opacity(
        opacity: onPressed == null ? .4 : 1,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: style?.backgroundColor ?? AppColors.surface,
            borderRadius: BorderRadius.circular(15),
          ),
          child: IconTheme(
            data: IconThemeData(
              size: iconSize ?? 22,
              color: color ?? style?.foregroundColor ?? AppColors.text,
            ),
            child: Center(child: icon),
          ),
        ),
      ),
    ),
  );
}

class AppPanel extends StatelessWidget {
  const AppPanel({
    super.key,
    required this.child,
    this.color,
    this.borderRadius,
    this.elevation = 0,
    this.margin,
    this.clipBehavior = Clip.none,
    this.shape,
  });
  final Widget child;
  final Color? color;
  final BorderRadius? borderRadius;
  final AppShape? shape;
  final double elevation;
  final EdgeInsetsGeometry? margin;
  final Clip clipBehavior;
  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    clipBehavior: clipBehavior,
    decoration: BoxDecoration(
      color: color ?? AppColors.surface,
      borderRadius:
          borderRadius ??
          shape?.borderRadius ??
          BorderRadius.circular(AppRadii.card),
      boxShadow: color == null ? AppShadows.card : null,
    ),
    child: child,
  );
}

class AppCard extends AppPanel {
  const AppCard({
    super.key,
    required super.child,
    super.color,
    super.elevation,
    super.margin = const EdgeInsets.only(bottom: 10),
    super.shape,
    super.clipBehavior,
  });
}

class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.contentPadding,
    this.isThreeLine = false,
    this.dense = false,
    this.enabled = true,
    this.selected = false,
  });
  final Widget? title, subtitle, leading, trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final bool isThreeLine, dense, enabled, selected;
  @override
  Widget build(BuildContext context) => AppTap(
    onTap: enabled ? onTap : null,
    child: Container(
      constraints: BoxConstraints(minHeight: dense ? 52 : 64),
      padding:
          contentPadding ??
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (leading != null) ...[
            IconTheme(
              data: const IconThemeData(
                color: AppColors.accentStrong,
                size: 21,
              ),
              child: leading!,
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)
                  DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                    child: title!,
                  ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.muted,
                    ),
                    child: subtitle!,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    ),
  );
}

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    this.radius = 20,
    this.backgroundColor,
    this.child,
  });
  final double radius;
  final Color? backgroundColor;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Container(
    width: radius * 2,
    height: radius * 2,
    decoration: BoxDecoration(
      color: backgroundColor ?? AppColors.selectedSurface,
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: child,
  );
}

class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    this.child = const SizedBox(width: 12, height: 12),
    this.label,
    this.isLabelVisible = true,
  });
  final Widget child;
  final Widget? label;
  final bool isLabelVisible;
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (isLabelVisible)
        Positioned(
          top: -7,
          right: -9,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.danger,
              borderRadius: BorderRadius.circular(12),
            ),
            child: DefaultTextStyle(
              style: const TextStyle(
                color: AppPalette.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
              child: label ?? const SizedBox(width: 3, height: 3),
            ),
          ),
        ),
    ],
  );
}

class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onSelected,
    this.onPressed,
    this.selectedColor,
    this.checkmarkColor,
    this.side,
    this.avatar,
    this.backgroundColor,
    this.padding,
    this.labelStyle,
    this.shape,
  });
  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onPressed;
  final Color? selectedColor, checkmarkColor, backgroundColor;
  final BorderSide? side;
  final Widget? avatar;
  final EdgeInsetsGeometry? padding;
  final TextStyle? labelStyle;
  final AppShape? shape;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: AppTap(
      onTap:
          onPressed ??
          (onSelected == null ? null : () => onSelected!(!selected)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? selectedColor ?? AppColors.text
              : backgroundColor ?? AppColors.subtle,
          borderRadius: shape?.borderRadius ?? BorderRadius.circular(14),
          border:
              selected &&
                  selectedColor != null &&
                  selectedColor != AppColors.accent
              ? Border.all(color: AppColors.accent, width: 1.6)
              : side != null && side != BorderSide.none
              ? Border.fromBorderSide(side!)
              : null,
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color:
                selected &&
                    (selectedColor ?? AppColors.text).computeLuminance() < .4
                ? AppPalette.white
                : AppColors.text,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (avatar != null) ...[avatar!, const SizedBox(width: 6)],
              Flexible(child: label),
            ],
          ),
        ),
      ),
    ),
  );
}

class AppSegment<T> {
  const AppSegment({
    required this.value,
    this.label,
    this.icon,
    this.enabled = true,
  });
  final T value;
  final Widget? label, icon;
  final bool enabled;
}

class AppSegments<T> extends StatelessWidget {
  const AppSegments({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
  });
  final List<AppSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.subtle,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: segments
          .map(
            (s) => Expanded(
              child: AppChip(
                label: Center(child: s.label ?? s.icon ?? const SizedBox()),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                selected: selected.contains(s.value),
                selectedColor: AppColors.accent,
                onSelected: !s.enabled || onSelectionChanged == null
                    ? null
                    : (_) => onSelectionChanged!({s.value}),
              ),
            ),
          )
          .toList(),
    ),
  );
}

class AppInputBorder {
  const AppInputBorder({
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.borderSide = BorderSide.none,
  });
  static const none = AppInputBorder();
  final BorderRadius borderRadius;
  final BorderSide borderSide;
}

class AppInput {
  const AppInput({
    this.labelText,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixText,
    this.suffixText,
    this.prefixIcon,
    this.suffixIcon,
    this.hintStyle,
    this.filled = true,
    this.fillColor,
    this.contentPadding,
    this.border,
    this.counterText,
  });
  final String? counterText;
  final String? labelText,
      hintText,
      helperText,
      errorText,
      prefixText,
      suffixText;
  final Widget? prefixIcon, suffixIcon;
  final TextStyle? hintStyle;
  final bool filled;
  final Color? fillColor;
  final EdgeInsetsGeometry? contentPadding;
  final AppInputBorder? border;
}

class AppField extends StatefulWidget {
  const AppField({
    super.key,
    this.searchBar = false,
    this.controller,
    this.initialValue,
    this.decoration = const AppInput(),
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.style,
    this.focusNode,
    this.inputFormatters,
  });
  final bool searchBar;
  final TextEditingController? controller;
  final String? initialValue;
  final AppInput decoration;
  final bool enabled, readOnly, obscureText, autofocus;
  final int? maxLines, minLines, maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged, onSubmitted;
  final VoidCallback? onTap;
  final TextStyle? style;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;
  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  late final FocusNode ownedFocus = FocusNode();
  FocusNode get fieldFocus => widget.focusNode ?? ownedFocus;
  late final TextEditingController owned = TextEditingController(
    text: widget.initialValue,
  );
  @override
  void initState() {
    super.initState();
    fieldFocus.addListener(focusChanged);
  }

  void focusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(AppField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? ownedFocus).removeListener(focusChanged);
      fieldFocus.addListener(focusChanged);
    }
  }

  @override
  void dispose() {
    fieldFocus.removeListener(focusChanged);
    ownedFocus.dispose();
    owned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.decoration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d.labelText != null) ...[
          Text(
            d.labelText!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          label: d.labelText,
          child: CupertinoTextField(
            controller: widget.controller ?? owned,
            focusNode: fieldFocus,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            obscureText: widget.obscureText,
            autofocus: widget.autofocus,
            maxLines: widget.maxLines,
            minLines: widget.minLines,
            maxLength: widget.maxLength,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            inputFormatters: widget.inputFormatters,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            onTap: widget.onTap,
            style:
                widget.style ??
                const TextStyle(
                  fontFamily: 'BeVietnam',
                  fontSize: 15,
                  color: AppColors.text,
                  height: 1.4,
                ),
            placeholder: d.hintText,
            placeholderStyle:
                (d.hintStyle ??
                        const TextStyle(fontSize: 14, fontFamily: 'BeVietnam'))
                    .copyWith(color: AppColors.muted),
            cursorColor: AppColors.accent,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: d.fillColor ?? AppColors.surface,
              borderRadius: BorderRadius.circular(
                widget.searchBar ? 28 : AppRadii.field,
              ),
              boxShadow: widget.searchBar ? AppShadows.control : null,
              border: Border.all(
                color: d.errorText != null
                    ? AppColors.danger
                    : fieldFocus.hasFocus
                    ? AppColors.accent
                    : widget.searchBar
                    ? AppPalette.transparent
                    : AppColors.controlBorder,
                width: fieldFocus.hasFocus || d.errorText != null ? 1.6 : 1,
              ),
            ),
            prefix: d.prefixIcon == null
                ? d.prefixText == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: Text(d.prefixText!),
                        )
                : Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: IconTheme(
                      data: const IconThemeData(
                        size: 21,
                        color: AppColors.muted,
                      ),
                      child: d.prefixIcon!,
                    ),
                  ),
            suffix:
                d.suffixIcon ??
                (d.suffixText == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Text(d.suffixText!),
                      )),
          ),
        ),
        if (d.errorText != null || d.helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              d.errorText ?? d.helperText!,
              style: TextStyle(
                fontSize: 12,
                color: d.errorText != null ? AppColors.danger : AppColors.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class AppFormField extends FormField<String> {
  final TextEditingController? controller;
  AppFormField({
    super.key,
    this.controller,
    String? initialValue,
    AppInput decoration = const AppInput(),
    super.enabled,
    bool readOnly = false,
    bool obscureText = false,
    bool autofocus = false,
    int? maxLines = 1,
    int? minLines,
    int? maxLength,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onFieldSubmitted,
    VoidCallback? onTap,
    TextStyle? style,
    super.validator,
    super.onSaved,
    List<TextInputFormatter>? inputFormatters,
  }) : super(
         initialValue: controller?.text ?? initialValue ?? '',
         builder: (state) => AppField(
           controller: controller,
           initialValue: initialValue,
           enabled: enabled,
           readOnly: readOnly,
           obscureText: obscureText,
           autofocus: autofocus,
           maxLines: maxLines,
           minLines: minLines,
           maxLength: maxLength,
           keyboardType: keyboardType,
           textInputAction: textInputAction,
           style: style,
           inputFormatters: inputFormatters,
           onTap: onTap,
           onSubmitted: onFieldSubmitted,
           decoration: AppInput(
             labelText: decoration.labelText,
             hintText: decoration.hintText,
             helperText: decoration.helperText,
             errorText: state.errorText ?? decoration.errorText,
             prefixIcon: decoration.prefixIcon,
             suffixIcon: decoration.suffixIcon,
             prefixText: decoration.prefixText,
             suffixText: decoration.suffixText,
             fillColor: decoration.fillColor,
             border: decoration.border,
           ),
           onChanged: (value) {
             state.didChange(value);
             onChanged?.call(value);
           },
         ),
       );
}

class AppToggleRow extends StatelessWidget {
  const AppToggleRow({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.secondary,
    this.contentPadding,
  });
  final EdgeInsetsGeometry? contentPadding;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? title, subtitle, secondary;
  @override
  Widget build(BuildContext context) => AppListRow(
    title: title,
    subtitle: subtitle,
    leading: secondary,
    contentPadding: contentPadding,
    onTap: onChanged == null ? null : () => onChanged!(!value),
    trailing: CupertinoSwitch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppColors.accent,
    ),
  );
}

class AppCheckRow extends StatelessWidget {
  const AppCheckRow({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.dense = false,
    this.contentPadding,
  });
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget? title, subtitle;
  final bool dense;
  final EdgeInsetsGeometry? contentPadding;
  @override
  Widget build(BuildContext context) => Semantics(
    checked: value ?? false,
    child: AppListRow(
      title: title,
      subtitle: subtitle,
      contentPadding: contentPadding,
      onTap: onChanged == null ? null : () => onChanged!(!(value ?? false)),
      trailing: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: value == true ? AppColors.text : AppColors.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.border),
        ),
        child: value == true
            ? const Icon(
                CupertinoIcons.check_mark,
                color: AppPalette.white,
                size: 17,
              )
            : null,
      ),
    ),
  );
}

class AppSelectItem<T> {
  const AppSelectItem({required this.value, required this.child});
  final T value;
  final Widget child;
}

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    this.value,
    required this.items,
    this.onChanged,
    this.isExpanded = false,
    this.hint,
  });
  final T? value;
  final List<AppSelectItem<T>>? items;
  final ValueChanged<T?>? onChanged;
  final bool isExpanded;
  final Widget? hint;
  @override
  Widget build(BuildContext context) {
    final matches = items?.where((i) => i.value == value).toList() ?? [];
    return AppOutlineButton(
      onPressed: onChanged == null
          ? null
          : () async {
              final picked = await showAppSheet<T>(
                context: context,
                builder: (ctx) => SafeArea(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final item in items ?? <AppSelectItem<T>>[])
                          AppListRow(
                            title: item.child,
                            trailing: item.value == value
                                ? const Icon(CupertinoIcons.check_mark)
                                : null,
                            onTap: () => Navigator.pop(ctx, item.value),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              if (picked != null) onChanged!(picked);
            },
      child: Row(
        mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Flexible(
            child: matches.isEmpty
                ? hint ?? const Text('Chọn')
                : matches.first.child,
          ),
          const SizedBox(width: 12),
          const Icon(CupertinoIcons.chevron_down, size: 15),
        ],
      ),
    );
  }
}

class AppSelectField<T> extends FormField<T> {
  AppSelectField({
    super.key,
    T? value,
    T? initialValue,
    required List<AppSelectItem<T>>? items,
    ValueChanged<T?>? onChanged,
    AppInput decoration = const AppInput(),
    super.validator,
  }) : super(
         initialValue: initialValue ?? value,
         builder: (state) => Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             if (decoration.labelText != null)
               Padding(
                 padding: const EdgeInsets.only(bottom: 8),
                 child: Text(decoration.labelText!),
               ),
             AppSelect<T>(
               value: state.value,
               items: items,
               isExpanded: true,
               onChanged: onChanged == null
                   ? null
                   : (v) {
                       state.didChange(v);
                       onChanged(v);
                     },
             ),
             if (state.hasError)
               Text(
                 state.errorText!,
                 style: const TextStyle(color: AppColors.danger, fontSize: 12),
               ),
           ],
         ),
       );
}

class AppMenuItem<T> {
  const AppMenuItem({required this.value, required this.child});
  final T value;
  final Widget child;
}

class AppMenu<T> extends StatelessWidget {
  const AppMenu({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.icon,
    this.tooltip,
    this.enabled = true,
    this.child,
  });
  final Widget? child;
  final List<AppMenuItem<T>> Function(BuildContext) itemBuilder;
  final ValueChanged<T>? onSelected;
  final Widget? icon;
  final String? tooltip;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    Future<void> open() async {
      final result = await showAppSheet<T>(
        context: context,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in itemBuilder(context))
                  AppListRow(
                    title: item.child,
                    onTap: () => Navigator.pop(ctx, item.value),
                  ),
              ],
            ),
          ),
        ),
      );
      if (result != null) onSelected?.call(result);
    }

    if (child != null) {
      return AppTap(
        label: tooltip ?? 'Tùy chọn',
        onTap: enabled ? open : null,
        child: child!,
      );
    }
    return AppIconButton(
      tooltip: tooltip ?? 'Tùy chọn',
      icon: child ?? icon ?? const Icon(CupertinoIcons.ellipsis),
      onPressed: !enabled ? null : open,
    );
  }
}

class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.scrollable = false,
  });
  final Widget? title, content;
  final List<Widget>? actions;
  final bool scrollable;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            DefaultTextStyle(
              style: const TextStyle(
                fontFamily: 'BeVietnam',
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
              child: title!,
            ),
          if (content != null) ...[const SizedBox(height: 16), content!],
          if (actions != null) ...[
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: actions!,
            ),
          ],
        ],
      ),
    ),
  );
}

Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showCupertinoDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: LayoutBuilder(
        builder: (context, available) => Center(
          child: Container(
            constraints: BoxConstraints(
              maxWidth: 420,
              maxHeight: available.maxHeight,
            ),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(30),
            ),
            clipBehavior: Clip.antiAlias,
            child: builder(ctx),
          ),
        ),
      ),
    ),
  ),
);

Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = false,
  Color? backgroundColor,
  AppShape? shape,
  bool useSafeArea = false,
  BoxConstraints? constraints,
}) => showCupertinoModalPopup<T>(
  context: context,
  builder: (ctx) => DefaultTextStyle(
    style: const TextStyle(
      fontFamily: 'BeVietnam',
      color: AppColors.text,
      fontSize: 15,
      height: 1.4,
    ),
    child: Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * .93,
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 14),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Flexible(
            child: MediaQuery.removePadding(
              context: ctx,
              removeTop: true,
              child: builder(ctx),
            ),
          ),
        ],
      ),
    ),
  ),
);

class AppNotice {
  const AppNotice({
    required this.content,
    this.duration = const Duration(seconds: 4),
    this.backgroundColor,
  });
  final Color? backgroundColor;
  final Widget content;
  final Duration duration;
}

class AppMessenger {
  AppMessenger._(this.context);
  final BuildContext context;
  static OverlayEntry? _entry;
  static Timer? _timer;
  static AppMessenger of(BuildContext context) => AppMessenger._(context);
  void hideCurrentSnackBar() {
    _timer?.cancel();
    _entry?.remove();
    _entry = null;
  }

  void showSnackBar(AppNotice notice) {
    hideCurrentSnackBar();
    final overlay = Overlay.of(context);
    _entry = OverlayEntry(
      builder: (ctx) => _NoticeLifetime(
        duration: notice.duration,
        onElapsed: hideCurrentSnackBar,
        child: Positioned(
          left: 20,
          right: 20,
          bottom:
              MediaQuery.viewInsetsOf(ctx).bottom +
              MediaQuery.paddingOf(ctx).bottom +
              24,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.text,
                borderRadius: BorderRadius.circular(22),
              ),
              child: DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: 'BeVietnam',
                  color: AppPalette.white,
                  fontSize: 14,
                ),
                child: Semantics(liveRegion: true, child: notice.content),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
  }
}

class _NoticeLifetime extends StatefulWidget {
  const _NoticeLifetime({
    required this.duration,
    required this.onElapsed,
    required this.child,
  });
  final Duration duration;
  final VoidCallback onElapsed;
  final Widget child;
  @override
  State<_NoticeLifetime> createState() => _NoticeLifetimeState();
}

class _NoticeLifetimeState extends State<_NoticeLifetime> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer(widget.duration, widget.onElapsed);
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AppSpinner extends StatelessWidget {
  const AppSpinner({super.key, this.strokeWidth = 2, this.color});
  final double strokeWidth;
  final Color? color;
  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: CupertinoActivityIndicator(color: color ?? AppColors.accent),
  );
}

class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.value});
  final double? value;
  @override
  Widget build(BuildContext context) => value == null
      ? const SizedBox(
          height: 26,
          child: Center(
            child: CupertinoActivityIndicator(
              radius: 8,
              color: AppColors.accent,
            ),
          ),
        )
      : Semantics(
          value: '${(value!.clamp(0, 1) * 100).round()}%',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 5,
              child: LayoutBuilder(
                builder: (context, size) => Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: AppColors.border),
                    ),
                    Container(
                      width: size.maxWidth * value!.clamp(0, 1),
                      color: AppColors.accent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
}

class AppRefresh extends StatefulWidget {
  const AppRefresh({super.key, required this.child, required this.onRefresh});
  final Widget child;
  final Future<void> Function() onRefresh;
  @override
  State<AppRefresh> createState() => _AppRefreshState();
}

class _AppRefreshState extends State<AppRefresh> {
  bool refreshing = false;
  double drag = 0;
  Future<void> refresh() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
          if (n is ScrollStartNotification) drag = 0;
          if (n is OverscrollNotification &&
              n.dragDetails != null &&
              n.overscroll < 0) {
            drag -= n.overscroll;
          }
          if (n is ScrollUpdateNotification &&
              n.dragDetails != null &&
              n.metrics.pixels < 0) {
            drag = -n.metrics.pixels;
          }
          if (n is ScrollEndNotification) {
            if (drag > 64) refresh();
            drag = 0;
          }
          return false;
        },
        child: Stack(
          children: [
            widget.child,
            if (refreshing)
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const CupertinoActivityIndicator(),
                  ),
                ),
              ),
          ],
        ),
      );
}

class AppDivider extends StatelessWidget {
  const AppDivider({
    super.key,
    this.height = 24,
    this.color,
    this.thickness = 1,
  });
  final double height, thickness;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: Container(height: thickness, color: color ?? AppColors.border),
    ),
  );
}

class AppHint extends StatelessWidget {
  const AppHint({super.key, required this.message, required this.child});
  final String message;
  final Widget child;
  @override
  Widget build(BuildContext context) => RawTooltip(
    semanticsTooltip: message,
    tooltipBuilder: (context, animation) => FadeTransition(
      opacity: animation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.text,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          message,
          style: const TextStyle(color: AppPalette.white, fontSize: 12),
        ),
      ),
    ),
    child: child,
  );
}

class AppFloatingButton extends StatelessWidget {
  const AppFloatingButton({
    super.key,
    this.onPressed,
    this.child,
    this.tooltip,
    this.backgroundColor,
    this.heroTag,
  });
  const AppFloatingButton.small({
    super.key,
    this.onPressed,
    this.child,
    this.tooltip,
    this.backgroundColor,
    this.heroTag,
  });
  AppFloatingButton.extended({
    super.key,
    this.onPressed,
    required Widget label,
    Widget? icon,
    this.tooltip,
    this.backgroundColor,
    this.heroTag,
  }) : child = Row(
         mainAxisSize: MainAxisSize.min,
         children: [
           if (icon != null) ...[icon, const SizedBox(width: 8)],
           label,
         ],
       );
  final VoidCallback? onPressed;
  final Widget? child;
  final String? tooltip;
  final Color? backgroundColor;
  final Object? heroTag;
  @override
  Widget build(BuildContext context) => AppHint(
    message: tooltip ?? '',
    child: AppButton(
      onPressed: onPressed,
      style: AppButtonStyle(
        backgroundColor: backgroundColor ?? AppColors.text,
        foregroundColor: AppPalette.white,
      ),
      child: child ?? const Icon(CupertinoIcons.add),
    ),
  );
}

abstract final class AppDates {
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

class AppTime {
  const AppTime({required this.hour, required this.minute});
  AppTime.fromDateTime(DateTime date) : hour = date.hour, minute = date.minute;
  final int hour, minute;
  String format(BuildContext context) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

class AppDateLabels {
  static AppDateLabels of(BuildContext context) => AppDateLabels();
  String formatCompactDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';
  String formatShortDate(DateTime date) => formatCompactDate(date);
  String formatTimeOfDay(AppTime time, {bool alwaysUse24HourFormat = true}) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}

Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) async {
  final seed = initialDate ?? DateTime.now();
  var selected = seed.isBefore(firstDate)
      ? firstDate
      : seed.isAfter(lastDate)
      ? lastDate
      : seed;
  return showAppSheet<DateTime>(
    context: context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                AppTextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                const Spacer(),
                AppTextButton(
                  onPressed: () => Navigator.pop(ctx, selected),
                  child: const Text('Chọn ngày'),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 250,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              initialDateTime: selected,
              minimumDate: firstDate,
              maximumDate: lastDate,
              onDateTimeChanged: (d) => selected = d,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<AppTime?> showAppTimePicker({
  required BuildContext context,
  required AppTime initialTime,
}) async {
  var date = DateTime(2026, 1, 1, initialTime.hour, initialTime.minute);
  final result = await showAppSheet<DateTime>(
    context: context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppTextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hủy'),
              ),
              AppTextButton(
                onPressed: () => Navigator.pop(ctx, date),
                child: const Text('Chọn giờ'),
              ),
            ],
          ),
          SizedBox(
            height: 240,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              use24hFormat: true,
              initialDateTime: date,
              onDateTimeChanged: (d) => date = d,
            ),
          ),
        ],
      ),
    ),
  );
  return result == null ? null : AppTime.fromDateTime(result);
}
