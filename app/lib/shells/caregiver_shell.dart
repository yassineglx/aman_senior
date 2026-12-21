import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/voice_a11y/voice_and_a11y_engine.dart';
import '../features/caregiver_dashboard/caregiver_overview_screen.dart';
import '../features/caregiver_dashboard/notification_center_screen.dart';
import '../features/onboarding_auth/profile_cndp_settings_screen.dart';
import '../features/pairing_permissions/pairing_hub_screen.dart';

class CaregiverShell extends ConsumerStatefulWidget {
  const CaregiverShell({super.key});

  @override
  ConsumerState<CaregiverShell> createState() => _CaregiverShellState();
}

class _CaregiverShellState extends ConsumerState<CaregiverShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final List<Widget> pages = <Widget>[
      CaregiverOverviewScreen(onOpenAlerts: () => setState(() => _index = 1)),
      const NotificationCenterScreen(),
      const PairingHubScreen(),
      const ProfileCndpSettingsScreen(),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int next) => setState(() => _index = next),
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: isAr ? 'نظرة عامة' : 'Aperçu',
          ),
          NavigationDestination(
            icon: const Icon(Icons.notifications_outlined),
            selectedIcon: const Icon(Icons.notifications_rounded),
            label: isAr ? 'التنبيهات' : 'Alertes',
          ),
          NavigationDestination(
            icon: const Icon(Icons.qr_code_rounded),
            label: isAr ? 'الربط' : 'Liaison',
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: isAr ? 'حسابي' : 'Profil',
          ),
        ],
      ),
    );
  }
}
