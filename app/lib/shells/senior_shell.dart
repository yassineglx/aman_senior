import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session/session_and_api_engine.dart';
import '../core/voice_a11y/voice_and_a11y_engine.dart';
import '../features/onboarding_auth/profile_cndp_settings_screen.dart';
import '../features/pairing_permissions/pairing_hub_screen.dart';
import 'senior_home_slots.dart';

class SeniorShell extends ConsumerWidget {
  const SeniorShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WidgetBuilder nextMed = ref.watch(nextMedicationSlotProvider);
    final WidgetBuilder dailyCheckin = ref.watch(dailyCheckinSlotProvider);
    final WidgetBuilder quickContacts = ref.watch(quickContactsSlotProvider);
    final WidgetBuilder assistanceBar = ref.watch(assistanceAndVoiceBarSlotProvider);
    final AuthSessionState session = ref.watch(authSessionStateProvider);
    final A11yPreferencesState prefs = ref.watch(a11yPreferencesProvider);
    final bool isAr = prefs.locale.languageCode == 'ar';
    final String firstName = (session.fullName ?? 'Senior').split(' ').take(2).join(' ');
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: const BorderRadiusDirectional.only(
                bottomStart: Radius.circular(28),
                bottomEnd: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        Text(
                          isAr ? 'مرحباً $firstName' : 'Bonjour $firstName',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              tooltip: isAr ? 'الأقارب' : 'Proches',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(builder: (_) => const PairingHubScreen()),
                                );
                              },
                              icon: const Icon(Icons.group_rounded, color: Colors.white),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              tooltip: isAr ? 'الإعدادات' : 'Réglages',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const ProfileCndpSettingsScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.settings_rounded, color: Colors.white),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.white.withValues(alpha: 0.18),
                                minimumSize: const Size(52, 48),
                                tapTargetSize: MaterialTapTargetSize.padded,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              onPressed: () {
                                final Locale next = switch (prefs.locale.toString()) {
                                  'fr' => const Locale('ar'),
                                  'ar' => const Locale('ar', 'MA'),
                                  _ => const Locale('fr'),
                                };
                                ref.read(a11yPreferencesProvider.notifier).setLocale(next);
                              },
                              child: Text(
                                switch (prefs.locale.toString()) {
                                  'ar' => 'عربي',
                                  'ar_MA' => 'دارجة',
                                  _ => 'FR | ع',
                                },
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      isAr
                          ? 'طمأنة أقاربك، بدون مراقبة'
                          : 'Rassurer vos proches, sans surveillance',
                      style: const TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsetsDirectional.all(16),
                children: <Widget>[
                  nextMed(context),
                  const SizedBox(height: 12),
                  dailyCheckin(context),
                  const SizedBox(height: 12),
                  quickContacts(context),
                  const SizedBox(height: 16),
                  assistanceBar(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
