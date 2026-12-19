import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/session/session_and_api_engine.dart';
import 'core/storage_sync/sync_and_storage_engine.dart';
import 'core/voice_a11y/voice_and_a11y_engine.dart';
import 'design_system/aman_theme.dart';
import 'design_system/non_medical_disclaimer_card.dart';
import 'design_system/senior_action_card_button.dart';
import 'design_system/senior_scaffold.dart';
import 'features/assistance_sos/assistance_bar_slot.dart';
import 'features/assistance_sos/quick_contacts_slot.dart';
import 'features/daily_checkin/one_tap_checkin_hero_card.dart';
import 'features/medications_doses/next_medication_slot.dart';
import 'features/onboarding_auth/welcome_role_screen.dart';
import 'l10n/app_localizations.dart';
import 'shells/admin_shell.dart';
import 'shells/caregiver_shell.dart';
import 'shells/senior_home_slots.dart';
import 'shells/senior_shell.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: <Override>[
        nextMedicationSlotProvider.overrideWithValue((_) => const NextMedicationSlotCard()),
        dailyCheckinSlotProvider.overrideWithValue((_) => const OneTapCheckinHeroCard()),
        quickContactsSlotProvider.overrideWithValue((_) => const QuickContactsSlotCard()),
        assistanceAndVoiceBarSlotProvider
            .overrideWithValue((_) => const AssistanceAndVoiceBarSlot()),
      ],
      child: const AmanSeniorApp(),
    ),
  );
}

class AmanSeniorApp extends ConsumerStatefulWidget {
  const AmanSeniorApp({super.key});

  @override
  ConsumerState<AmanSeniorApp> createState() => _AmanSeniorAppState();
}

class _AmanSeniorAppState extends ConsumerState<AmanSeniorApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_bootstrapSessionAndSync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_flushOfflineOutbox());
    }
  }

  Future<void> _bootstrapSessionAndSync() async {
    final AuthSessionState current = ref.read(authSessionStateProvider);
    if (!current.isAuthenticated) {
      final AuthSessionState? restored =
          await ref.read(sessionAndApiEngineProvider).restoreSession();
      if (mounted && restored != null && restored.isAuthenticated) {
        ref.read(authSessionStateProvider.notifier).state = restored;
      }
    }
    await _flushOfflineOutbox();
  }

  Future<void> _flushOfflineOutbox() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    if (!session.isAuthenticated || session.accessToken == null) return;
    try {
      await ref.read(syncAndStorageEngineProvider).flushPendingMutations(
            ref.read(sessionAndApiEngineProvider).dio,
            session.accessToken,
          );
    } catch (_) {
      // Offline or test stub: retry on next resume.
    }
  }

  @override
  Widget build(BuildContext context) {
    final A11yPreferencesState prefs = ref.watch(a11yPreferencesProvider);
    final AuthSessionState session = ref.watch(authSessionStateProvider);

    final Widget home;
    if (!session.isAuthenticated) {
      home = const WelcomeRoleScreen();
    } else if (!session.disclaimerAccepted) {
      home = const _DisclaimerGateScreen();
    } else {
      home = switch (session.role) {
        AppUserRole.proche => const CaregiverShell(),
        AppUserRole.admin => const AdminConsoleShell(),
        AppUserRole.senior || null => const SeniorShell(),
      };
    }

    return MaterialApp(
      title: 'Aman Senior',
      debugShowCheckedModeBanner: false,
      locale: prefs.locale,
      supportedLocales: const <Locale>[
        Locale('fr'),
        Locale('ar'),
        Locale('ar', 'MA'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AmanTheme.build(prefs.themeVariant, locale: prefs.locale),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(prefs.fontScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: home,
    );
  }
}

class _DisclaimerGateScreen extends ConsumerWidget {
  const _DisclaimerGateScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthSessionState current = ref.watch(authSessionStateProvider);
    return SeniorScaffold(
      title: 'Information importante',
      subtitle: 'Avant de commencer',
      body: Padding(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const NonMedicalDisclaimerCard(),
            const Spacer(),
            SeniorActionCardButton(
              icon: Icons.check_rounded,
              label: "J'ai compris et j'accepte",
              onPressed: () async {
                final AuthSessionState updated =
                    await ref.read(sessionAndApiEngineProvider).acceptDisclaimer(current);
                ref.read(authSessionStateProvider.notifier).state = updated;
              },
            ),
          ],
        ),
      ),
    );
  }
}
