import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import 'help_request_screen.dart';

/// Isolated Senior Home bottom slot for FE-05 (Aide/SOS + Voice pill).
class AssistanceAndVoiceBarSlot extends ConsumerWidget {
  const AssistanceAndVoiceBarSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';

    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('home_help_sos_button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AmanPalette.light.urgentSosRed,
              side: BorderSide(color: AmanPalette.light.urgentSosRed, width: 1.8),
              minimumSize: const Size.fromHeight(58),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HelpRequestScreen()),
              );
            },
            icon: const Icon(Icons.support_rounded, size: 22),
            label: Text(
              isAr ? 'مساعدة / SOS' : 'Aide / SOS',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            key: const Key('home_voice_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AmanPalette.light.brandPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(58),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () {
              ref.read(voiceA11yEngineProvider).speakReminder(
                    isAr ? 'كيف يمكنني مساعدتك اليوم؟' : 'Comment puis-je vous aider ?',
                    locale: locale,
                  );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isAr
                        ? 'المساعد الصوتي دون إنترنت جاهز (FE-07)'
                        : 'Assistant vocal hors-ligne prêt (FE-07)',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.mic_rounded, size: 22),
            label: Text(
              isAr ? 'تحدث' : 'Parler',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
