import 'package:flutter/cupertino.dart';

/// Static mobile palette. Pair semantic foregrounds with their named surfaces.
abstract final class AppColors {
  static const header = Color(0xFFE3F8F3);
  static const accent = Color(0xFF006B70);
  static const accentStrong = Color(0xFF005D58);
  static const selectedSurface = Color(0xFFDCF5EC);
  static const secondarySurface = Color(0xFFE5F1F7);
  static const text = Color(0xFF12252D);
  static const muted = Color(0xFF506470);
  static const background = Color(0xFFF3F7F9);
  static const surface = Color(0xFFFFFFFF);
  static const clearSurface = Color(0xF5FFFFFF);
  static const warmDetail = Color(0xFFFFBA79);
  static const coolDetail = Color(0xFF84CBEF);
  static const mintDetail = Color(0xFF65DBBF);
  static const lilacDetail = Color(0xFFC0B4F4);
  static const headerWash = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [header, background],
  );
  static const subtle = Color(0xFFEEF3F6);
  static const border = Color(0xFFD6E2E8);
  static const controlBorder = Color(0xFF778F9B);
  static const onPhoto = Color(0xDD092D39);
  static const saved = Color(0xFFC33255);
  static const warning = Color(0xFF89500F);
  static const warningSurface = Color(0xFFFFF2DB);
  static const success = Color(0xFF146643);
  static const successSurface = Color(0xFFE2F5E9);
  static const danger = Color(0xFFB1263F);
  static const dangerSurface = Color(0xFFFDE9ED);
  static const position = Color(0xFF2468B0);
}

abstract final class AppShadows {
  static const listing = [
    BoxShadow(color: Color(0x0D0D3941), blurRadius: 12, offset: Offset(0, 3)),
  ];
  static const card = [
    BoxShadow(color: Color(0x0B0B394F), blurRadius: 14, offset: Offset(0, 4)),
  ];
  static const control = [
    BoxShadow(color: Color(0x100B394F), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const floating = [
    BoxShadow(color: Color(0x1D0D3340), blurRadius: 20, offset: Offset(0, 4)),
  ];
}

abstract final class AppRadii {
  static const listing = 16.0;
  static const field = 15.0;
  static const card = 16.0;
  static const button = 16.0;
  static const navigation = 26.0;
}

abstract final class AppLayout {
  static const pageGutter = 20.0;
  static const sectionGap = 24.0;
  static const navigationClearance = 100.0;
  static EdgeInsets pageInsets(
    BuildContext context, {
    double top = 24,
    double bottom = 24,
    double horizontal = pageGutter,
  }) => EdgeInsets.fromLTRB(
    horizontal,
    top,
    horizontal,
    bottom + MediaQuery.paddingOf(context).bottom,
  );
}

abstract final class AppType {
  static const listingTitle = TextStyle(
    fontSize: 17,
    height: 1.34,
    letterSpacing: -.4,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
  static const price = TextStyle(
    fontSize: 22,
    height: 1.22,
    letterSpacing: -.7,
    fontWeight: FontWeight.w700,
    color: AppColors.accent,
  );
  static const itemTitle = TextStyle(
    fontSize: 16,
    height: 1.35,
    letterSpacing: -.28,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
  static const label = TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
  static const pageTitle = TextStyle(
    fontSize: 27,
    height: 1.22,
    fontWeight: FontWeight.w700,
    letterSpacing: -.85,
    color: AppColors.text,
  );
  static const sectionTitle = TextStyle(
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -.4,
    color: AppColors.text,
  );
  static const body = TextStyle(
    fontSize: 15,
    height: 1.45,
    color: AppColors.text,
  );
  static const supporting = TextStyle(
    fontSize: 13,
    height: 1.45,
    color: AppColors.muted,
  );
}
