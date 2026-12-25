import 'package:flutter/cupertino.dart';

/// Warm surfaces and coral actions drawn from the supplied mobile references.
abstract final class AppColors {
  static const accent = Color(0xFFC64229);
  static const background = Color(0xFFFAF9F6);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF182E2B);
  static const muted = Color(0xFF596965);
  static const softOrange = Color(0xFFFFE9DD);
  static const softGreen = Color(0xFFDCF1E8);
  static const pine = Color(0xFF156353);
  static const subtle = Color(0xFFF0F2EE);
  static const danger = Color(0xFFAD302D);
  static const border = Color(0xFFDCE3DF);
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x09182E2B), blurRadius: 12, offset: Offset(0, 3)),
  ];
  static const control = [
    BoxShadow(color: Color(0x0F182E2B), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const floating = [
    BoxShadow(color: Color(0x20182E2B), blurRadius: 24, offset: Offset(0, 7)),
  ];
}

abstract final class AppRadii {
  static const field = 13.0;
  static const card = 16.0;
  static const button = 14.0;
  static const navigation = 34.0;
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
  static const price = TextStyle(
    fontSize: 19,
    height: 1.24,
    letterSpacing: -.5,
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
