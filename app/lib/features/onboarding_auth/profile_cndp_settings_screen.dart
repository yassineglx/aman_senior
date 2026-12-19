import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import '../../design_system/non_medical_disclaimer_card.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';

class ProfileCndpSettingsScreen extends ConsumerWidget {
  const ProfileCndpSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final A11yPreferencesState prefs = ref.watch(a11yPreferencesProvider);
    final AuthSessionState session = ref.watch(authSessionStateProvider);

    return SeniorScaffold(
      title: 'Paramètres & Confidentialité',
      subtitle: 'CNDP Loi 09-08 • Accessibilité',
      showHomeButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('Thème visuel (WCAG 2.2)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AmanThemeVariant.values.map((AmanThemeVariant v) {
                        return ChoiceChip(
                          label: Text(switch (v) {
                            AmanThemeVariant.light => 'Clair',
                            AmanThemeVariant.dark => 'Sombre',
                            AmanThemeVariant.highContrast => 'Contraste élevé',
                          }),
                          selected: prefs.themeVariant == v,
                          onSelected: (_) => ref.read(a11yPreferencesProvider.notifier).setTheme(v),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Taille du texte : ${(prefs.fontScale * 100).round()}%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Slider(
                      value: prefs.fontScale,
                      min: 1.0,
                      max: 2.0,
                      divisions: 10,
                      onChanged: (double v) => ref.read(a11yPreferencesProvider.notifier).setFontScale(v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            NonMedicalDisclaimerCard(locale: prefs.locale),
            const SizedBox(height: 14),
            SeniorActionCardButton(
              icon: Icons.download_rounded,
              label: 'Exporter mes données (CNDP)',
              outlined: true,
              onPressed: () async {
                final Map<String, dynamic> data = await ref.read(sessionAndApiEngineProvider).exportMyData(session);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Export prêt (${data['lawReference'] ?? 'CNDP 09-08'})')),
                  );
                }
              },
            ),
            const SizedBox(height: 10),
            SeniorActionCardButton(
              icon: Icons.logout_rounded,
              label: 'Se déconnecter',
              outlined: true,
              onPressed: () async {
                final bool ok = await BinaryConfirmDialog.show(
                  context,
                  title: 'Se déconnecter ?',
                  message: 'Vos rappels locaux restent actifs sur cet appareil.',
                  destructive: false,
                );
                if (ok) {
                  await ref.read(sessionAndApiEngineProvider).logout(session);
                  ref.read(authSessionStateProvider.notifier).state = const AuthSessionState.unauthenticated();
                  if (context.mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
