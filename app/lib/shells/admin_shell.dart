import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session/session_and_api_engine.dart';
import '../design_system/aman_theme.dart';
import '../features/caregiver_dashboard/caregiver_repository.dart';

class AdminConsoleShell extends ConsumerStatefulWidget {
  const AdminConsoleShell({super.key});

  @override
  ConsumerState<AdminConsoleShell> createState() => _AdminConsoleShellState();
}

class _AdminConsoleShellState extends ConsumerState<AdminConsoleShell> {
  String _status = 'Supervision technique — zéro accès aux données médicales (RF-6.1)';
  List<Map<String, dynamic>> _fallbacks = const <Map<String, dynamic>>[];

  Future<void> _advanceClock() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final Map<String, dynamic> res =
          await ref.read(caregiverRepositoryProvider).advanceDemoClock(session, 35);
      final List<Map<String, dynamic>> msgs =
          await ref.read(caregiverRepositoryProvider).fetchOutboundFallbacks(session);
      if (mounted) {
        setState(() {
          _status = 'Horloge avancée +35 min → ${res['virtualNowUtc']} '
              '(doses manquées: ${res['missedDosesTransitioned']})';
          _fallbacks = msgs;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Simulation /dev désactivée ou backend inaccessible.');
      }
    }
  }

  Future<void> _resetClock() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      await ref.read(caregiverRepositoryProvider).resetDemoClock(session);
      if (mounted) {
        setState(() => _status = 'Horloge réinitialisée à l’heure réelle UTC.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Impossible de réinitialiser l’horloge.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aman Senior — Admin Technique'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () {
              ref.read(authSessionStateProvider.notifier).state =
                  const AuthSessionState.unauthenticated();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Architecture Aveugle (Privacy-Blind)',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(_status),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: <Widget>[
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AmanPalette.light.brandPrimary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _advanceClock,
                        icon: const Icon(Icons.fast_forward_rounded),
                        label: const Text('Démo +35 min'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _resetClock,
                        icon: const Icon(Icons.restore_rounded),
                        label: const Text('Reset horloge'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Messages Fallback WhatsApp / SMS / Email (${_fallbacks.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final Map<String, dynamic> m in _fallbacks)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('${m['channel']} → ${m['destination']}'),
                subtitle: Text('${m['safeBody']}'),
              ),
            ),
        ],
      ),
    );
  }
}
