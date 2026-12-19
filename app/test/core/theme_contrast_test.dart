import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Light and Dark palettes exceed WCAG 2.2 AA (4.5:1) and High-Contrast exceeds AAA (7.0:1)', () {
    expect(
      AmanTheme.contrastRatio(AmanPalette.light.textPrimary, AmanPalette.light.surfaceCard),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AmanTheme.contrastRatio(AmanPalette.light.brandPrimary, Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AmanTheme.contrastRatio(AmanPalette.dark.textPrimary, AmanPalette.dark.surfaceCard),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AmanTheme.contrastRatio(
        AmanPalette.highContrast.textPrimary,
        AmanPalette.highContrast.surfaceCard,
      ),
      greaterThanOrEqualTo(7.0),
    );
    expect(
      AmanTheme.contrastRatio(AmanPalette.highContrast.brandPrimary, Colors.white),
      greaterThanOrEqualTo(7.0),
    );
  });
}
