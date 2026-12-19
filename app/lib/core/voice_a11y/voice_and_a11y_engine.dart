import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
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

/// Deep Engine 4: VoiceAndA11yEngine
/// - Real offline FlutterTts (ar-MA -> ar-SA -> fr-FR fallback)
/// - Real SpeechToText live microphone capture with graceful fallback
/// - Deterministic FR/AR/Darija 4-intent parser + WCAG 200% scaling state
abstract interface class VoiceAndA11yEngine {
  Future<void> speakReminder(String text, {required Locale locale});
  Future<bool> startListening({
    required Locale locale,
    required void Function(String recognizedWords, bool isFinal) onResult,
  });
  Future<void> stopListening();
  SeniorVoiceIntent parseUtterance(String utterance);
}

class DefaultVoiceAndA11yEngine implements VoiceAndA11yEngine {
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;

  @override
  Future<void> speakReminder(String text, {required Locale locale}) async {
    try {
      await _tts.stop().timeout(const Duration(milliseconds: 500));
      final List<String> candidates = locale.languageCode == 'ar'
          ? <String>['ar-MA', 'ar-SA', 'ar', 'fr-FR']
          : <String>['fr-FR', 'fr'];
      for (final String tag in candidates) {
        try {
          await _tts.setLanguage(tag).timeout(const Duration(milliseconds: 500));
          break;
        } catch (_) {
          continue;
        }
      }
      await _tts.setSpeechRate(0.45).timeout(const Duration(milliseconds: 500));
      await _tts.setPitch(1.0).timeout(const Duration(milliseconds: 500));
      await _tts.speak(text).timeout(const Duration(seconds: 2));
    } catch (_) {
      // Safe no-op in headless widget tests or devices lacking TTS engines.
    }
  }

  @override
  Future<bool> startListening({
    required Locale locale,
    required void Function(String recognizedWords, bool isFinal) onResult,
  }) async {
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize();
      }
      if (!_speechReady) return false;
      final String localeId = locale.toString() == 'ar_MA'
          ? 'ar_MA'
          : (locale.languageCode == 'ar' ? 'ar_SA' : 'fr_FR');
      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
        onResult: (SpeechRecognitionResult result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {
      // Safe fallback.
    }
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
