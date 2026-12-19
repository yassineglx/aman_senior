import 'dart:math' as math;
import 'package:flutter/material.dart';

enum AmanThemeVariant { light, dark, highContrast }

class AmanPalette {
  const AmanPalette({
    required this.surfaceBackground,
    required this.surfaceCard,
    required this.textPrimary,
    required this.textSecondary,
    required this.brandPrimary,
    required this.checkinSuccess,
    required this.warningAmber,
    required this.urgentSosRed,
    required this.borderSubtle,
  });

  final Color surfaceBackground;
  final Color surfaceCard;
  final Color textPrimary;
  final Color textSecondary;
  final Color brandPrimary;
  final Color checkinSuccess;
  final Color warningAmber;
  final Color urgentSosRed;
  final Color borderSubtle;

  static const AmanPalette light = AmanPalette(
    surfaceBackground: Color(0xFFFAF8F5),
    surfaceCard: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF14212A),
    textSecondary: Color(0xFF415361),
    brandPrimary: Color(0xFF0F6B63),
    checkinSuccess: Color(0xFF1B7A43),
    warningAmber: Color(0xFFB45309),
    urgentSosRed: Color(0xFFB91C1C),
    borderSubtle: Color(0xFFD5DCE2),
  );

  static const AmanPalette dark = AmanPalette(
    surfaceBackground: Color(0xFF121619),
    surfaceCard: Color(0xFF1C2227),
    textPrimary: Color(0xFFF3F6F8),
    textSecondary: Color(0xFFB8C5D0),
    brandPrimary: Color(0xFF38B2A6),
    checkinSuccess: Color(0xFF4ADE80),
    warningAmber: Color(0xFFFBBF24),
    urgentSosRed: Color(0xFFF87171),
    borderSubtle: Color(0xFF2E3840),
  );

  static const AmanPalette highContrast = AmanPalette(
    surfaceBackground: Color(0xFFFFFFFF),
    surfaceCard: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF111111),
    brandPrimary: Color(0xFF004D40),
    checkinSuccess: Color(0xFF005A2B),
    warningAmber: Color(0xFF7C2D12),
    urgentSosRed: Color(0xFF880000),
    borderSubtle: Color(0xFF000000),
  );
}

class AmanTheme {
  const AmanTheme._();

  static double contrastRatio(Color a, Color b) {
    final double l1 = a.computeLuminance();
    final double l2 = b.computeLuminance();
    final double brightest = math.max(l1, l2);
    final double darkest = math.min(l1, l2);
    return (brightest + 0.05) / (darkest + 0.05);
  }

  static ThemeData build(AmanThemeVariant variant, {required Locale locale}) {
    final AmanPalette p = switch (variant) {
      AmanThemeVariant.light => AmanPalette.light,
      AmanThemeVariant.dark => AmanPalette.dark,
      AmanThemeVariant.highContrast => AmanPalette.highContrast,
    };
    final bool isDark = variant == AmanThemeVariant.dark;
    final bool isArabic = locale.languageCode == 'ar';

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      fontFamily: isArabic ? 'Cairo' : 'Plus Jakarta Sans',
      scaffoldBackgroundColor: p.surfaceBackground,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: p.brandPrimary,
        onPrimary: isDark ? const Color(0xFF0B1114) : Colors.white,
        secondary: p.checkinSuccess,
        onSecondary: isDark ? const Color(0xFF0B1114) : Colors.white,
        error: p.urgentSosRed,
        onError: isDark ? const Color(0xFF0B1114) : Colors.white,
        surface: p.surfaceCard,
        onSurface: p.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: p.surfaceCard,
        elevation: variant == AmanThemeVariant.highContrast ? 0 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: p.borderSubtle,
            width: variant == AmanThemeVariant.highContrast ? 2 : 1,
          ),
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: p.textPrimary, height: 1.3),
        titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.textPrimary, height: 1.35),
        bodyLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: p.textPrimary, height: 1.45),
        bodyMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w400, color: p.textSecondary, height: 1.45),
      ),
    );
  }
}
