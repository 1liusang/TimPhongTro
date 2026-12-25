import 'dart:math' as math;

import 'package:doan/ui/design_system.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';

double ratio(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return math.max(x, y) / math.min(x, y);
}

void main() {
  test('mobile text and action labels remain readable on their surfaces', () {
    const pairs = [
      (AppColors.text, AppColors.header),
      (AppColors.muted, AppColors.header),
      (AppColors.accent, AppColors.header),
      (AppColors.surface, AppColors.accent),
      (AppColors.text, AppColors.selectedSurface),
      (AppColors.accentStrong, AppColors.selectedSurface),
      (AppColors.accentStrong, AppColors.secondarySurface),
      (AppColors.muted, AppColors.secondarySurface),
      (AppColors.muted, AppColors.selectedSurface),
      (AppColors.warning, AppColors.warningSurface),
      (AppColors.success, AppColors.successSurface),
      (AppColors.danger, AppColors.dangerSurface),
      (AppColors.saved, AppColors.surface),
      (AppColors.surface, AppColors.danger),
    ];
    for (final (fg, bg) in pairs) {
      expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg on $bg');
    }
    for (final bg in [
      AppColors.background,
      AppColors.surface,
      AppColors.subtle,
    ]) {
      for (final fg in [
        AppColors.text,
        AppColors.muted,
        AppColors.accent,
        AppColors.danger,
      ]) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg on $bg');
      }
      expect(ratio(AppColors.controlBorder, bg), greaterThanOrEqualTo(3.0));
    }
    // White is the brightest possible photograph behind the overlay.
    final overlay = Color.alphaBlend(AppColors.onPhoto, AppColors.surface);
    expect(ratio(AppColors.surface, overlay), greaterThanOrEqualTo(4.5));
    // The light location label also needs to work over a black photograph.
    final label = Color.alphaBlend(
      AppColors.clearSurface,
      const Color(0xFF000000),
    );
    expect(ratio(AppColors.accentStrong, label), greaterThanOrEqualTo(4.5));
  });
}
