import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../design_system/aman_theme.dart';

enum SeniorVoiceIntentType { nextMedication, confirmCheckin, openHelp, callContact, unknown }

class SeniorVoiceIntent {
  const SeniorVoiceIntent(this.type, {this.contactQuery});
  final SeniorVoiceIntentType type;
  final String? contactQuery;
}

class A11yPreferencesState {
  const A11yPreferencesState({
    this.locale = const Locale('fr'),
    this.themeVariant = AmanThemeVariant.light,
    this.fontScale = 1.15,
  });

  final Locale locale;
  final AmanThemeVariant themeVariant;
  final double fontScale;

  A11yPreferencesState copyWith({
    Locale? locale,
    AmanThemeVariant? themeVariant,
    double? fontScale,
  }) {
    return A11yPreferencesState(
      locale: locale ?? this.locale,
      themeVariant: themeVariant ?? this.themeVariant,
      fontScale: (fontScale ?? this.fontScale).clamp(1.0, 2.0),
    );
  }
}

/// Deep Engine 4: VoiceAndA11yEngine (offline TTS/STT intent contract + locale/theme/200% font scale).
abstract interface class VoiceAndA11yEngine {
  Future<void> speakReminder(String text, {required Locale locale});
  SeniorVoiceIntent parseUtterance(String utterance);
}

class DefaultVoiceAndA11yEngine implements VoiceAndA11yEngine {
  @override
  Future<void> speakReminder(String text, {required Locale locale}) async {
    // Wired to flutter_tts in FE-07 with ar_MA -> ar_SA -> fr_FR fallback.
  }

  @override
  SeniorVoiceIntent parseUtterance(String utterance) {
    final String normalized = utterance.toLowerCase().trim();
    if (normalized.contains('prochain') ||
        normalized.contains('médicament') ||
        normalized.contains('medicament') ||
        normalized.contains('دوائي') ||
        normalized.contains('الدوا')) {
      return const SeniorVoiceIntent(SeniorVoiceIntentType.nextMedication);
    }
    if (normalized.contains('je vais bien') ||
        normalized.contains('أنا بخير') ||
        normalized.contains('بيخير')) {
      return const SeniorVoiceIntent(SeniorVoiceIntentType.confirmCheckin);
    }
    if (normalized.startsWith('appelle ') ||
        normalized.contains('اتصل بـ ') ||
        normalized.contains('عيط لـ ')) {
      final String target = normalized
          .replaceFirst('appelle ', '')
          .replaceFirst('اتصل بـ ', '')
          .replaceFirst('عيط لـ ', '')
          .trim();
      return SeniorVoiceIntent(SeniorVoiceIntentType.callContact, contactQuery: target);
    }
    if (normalized.contains('aide') ||
        normalized.contains('مساعدة') ||
        normalized.contains('عاونوني')) {
      return const SeniorVoiceIntent(SeniorVoiceIntentType.openHelp);
    }
    return const SeniorVoiceIntent(SeniorVoiceIntentType.unknown);
  }
}

class A11yPreferencesNotifier extends StateNotifier<A11yPreferencesState> {
  A11yPreferencesNotifier() : super(const A11yPreferencesState());

  void setLocale(Locale locale) => state = state.copyWith(locale: locale);
  void setTheme(AmanThemeVariant variant) => state = state.copyWith(themeVariant: variant);
  void setFontScale(double scale) => state = state.copyWith(fontScale: scale);
}

final StateNotifierProvider<A11yPreferencesNotifier, A11yPreferencesState> a11yPreferencesProvider =
    StateNotifierProvider<A11yPreferencesNotifier, A11yPreferencesState>(
  (Ref ref) => A11yPreferencesNotifier(),
);

final Provider<VoiceAndA11yEngine> voiceA11yEngineProvider = Provider<VoiceAndA11yEngine>(
  (Ref ref) => DefaultVoiceAndA11yEngine(),
);
