import 'package:flutter/cupertino.dart';

/// Warm surfaces and coral actions drawn from the supplied mobile references.
abstract final class AppColors {
  static const accent = Color(0xFFD14630);
  static const background = Color(0xFFF0F2EA);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF1D2C26);
  static const muted = Color(0xFF626A63);
  static const softOrange = Color(0xFFFFE3CC);
  static const softGreen = Color(0xFFE2F3A8);
  static const border = Color(0xFFD9E0D4);
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0D1D2C26), blurRadius: 18, offset: Offset(0, 6)),
  ];
  static const control = [
    BoxShadow(color: Color(0x121D2C26), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const floating = [
    BoxShadow(color: Color(0x301D2C26), blurRadius: 30, offset: Offset(0, 12)),
  ];
}

abstract final class AppRadii {
  static const field = 18.0;
  static const card = 24.0;
  static const button = 26.0;
  static const navigation = 32.0;
}

abstract final class AppLayout {
  static const pageGutter = 20.0;
  static const sectionGap = 24.0;
  static const navigationClearance = 96.0;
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
  static const pageTitle = TextStyle(
    fontSize: 28,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -.7,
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
