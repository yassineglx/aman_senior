import 'package:flutter/material.dart';
import '../features/caregiver_dashboard/caregiver_overview_screen.dart';
import '../features/caregiver_dashboard/notification_center_screen.dart';
import '../features/onboarding_auth/profile_cndp_settings_screen.dart';
import '../features/pairing_permissions/pairing_hub_screen.dart';

class CaregiverShell extends StatefulWidget {
  const CaregiverShell({super.key});

  @override
  State<CaregiverShell> createState() => _CaregiverShellState();
}

class _CaregiverShellState extends State<CaregiverShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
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
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Aperçu'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications_rounded), label: 'Alertes'),
          NavigationDestination(icon: Icon(Icons.qr_code_rounded), label: 'Liaison'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
        ],
      ),
    );
  }
}
