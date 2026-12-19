import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session/session_and_api_engine.dart';
import '../design_system/aman_theme.dart';
import '../features/caregiver_dashboard/caregiver_repository.dart';

/// Matches reference screen 16-admin-console-web-fr.png (Privacy-Blind Web & Mobile Admin Console).
class AdminConsoleShell extends ConsumerStatefulWidget {
  const AdminConsoleShell({super.key});

  @override
  ConsumerState<AdminConsoleShell> createState() => _AdminConsoleShellState();
}

class _AdminConsoleShellState extends ConsumerState<AdminConsoleShell> {
  Map<String, dynamic>? _health;
  List<Map<String, dynamic>> _users = const <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _auditLogs = const <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _fallbacks = const <Map<String, dynamic>>[];
  String _statusBanner = 'Architecture Privacy-Blind : zéro accès aux données médicales (RF-6.1)';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<Map<String, dynamic>> h = await api.dio.get<Map<String, dynamic>>(
        '/api/v1/admin/system-health',
        options: api.authHeaders(session.accessToken),
      );
      final Response<dynamic> u = await api.dio.get<dynamic>(
        '/api/v1/admin/users',
        options: api.authHeaders(session.accessToken),
      );
      final Response<dynamic> a = await api.dio.get<dynamic>(
        '/api/v1/admin/audit-logs',
        options: api.authHeaders(session.accessToken),
      );
      if (mounted) {
        setState(() {
          _health = h.data;
          _users = u.data is List<dynamic>
              ? (u.data as List<dynamic>)
                  .whereType<Map<dynamic, dynamic>>()
                  .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
                  .toList()
              : const <Map<String, dynamic>>[];
          _auditLogs = a.data is List<dynamic>
              ? (a.data as List<dynamic>)
                  .whereType<Map<dynamic, dynamic>>()
                  .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
                  .toList()
              : const <Map<String, dynamic>>[];
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusBanner = 'API /admin inaccessible — vérifiez votre session ADMIN.';
        });
      }
    }
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    final String nextStatus = user['status'] == 'BLOCKED' ? 'ACTIVE' : 'BLOCKED';
    await api.dio.put<Map<String, dynamic>>(
      '/api/v1/admin/users/${user['id']}/status',
      data: <String, Object?>{'status': nextStatus, 'reason': 'Action console admin'},
      options: api.authHeaders(session.accessToken),
    );
    await _refresh();
  }

  Future<void> _advanceClock() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final Map<String, dynamic> res =
          await ref.read(caregiverRepositoryProvider).advanceDemoClock(session, 35);
      final List<Map<String, dynamic>> msgs =
          await ref.read(caregiverRepositoryProvider).fetchOutboundFallbacks(session);
      if (mounted) {
        setState(() {
          _statusBanner = 'Horloge +35 min → ${res['virtualNowUtc']} '
              '(doses manquées : ${res['missedDosesTransitioned']})';
          _fallbacks = msgs;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _statusBanner = 'Simulation /dev désactivée.');
      }
    }
  }

  Future<void> _resetClock() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      await ref.read(caregiverRepositoryProvider).resetDemoClock(session);
      if (mounted) {
        setState(() => _statusBanner = 'Horloge réinitialisée à l’heure réelle UTC.');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? metrics =
        (_health?['deliveryMetrics'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>();
    final AmanPalette p = AmanPalette.light;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.brandPrimary,
        foregroundColor: Colors.white,
        title: const Text('Supervision Technique — Privacy-Blind'),
        actions: <Widget>[
          IconButton(tooltip: 'Actualiser', onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                Text(_statusBanner, style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    _KpiCard(title: 'API & Base', value: '${_health?['status'] ?? '—'} ✓', color: p.checkinSuccess),
                    _KpiCard(title: 'Transport', value: '${_health?['transportMode'] ?? 'SSE'}', color: p.brandPrimary),
                    _KpiCard(title: 'Envoyées', value: '${metrics?['sent'] ?? 0}', color: p.brandPrimary),
                    _KpiCard(title: 'Échecs', value: '${metrics?['failed'] ?? 0}', color: p.warningAmber),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: <Widget>[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: p.brandPrimary, foregroundColor: Colors.white),
                      onPressed: _advanceClock,
                      icon: const Icon(Icons.fast_forward_rounded),
                      label: const Text('Simuler +35 min'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _resetClock,
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('Reset horloge'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('Comptes techniques (identifiants masqués)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final Map<String, dynamic> u in _users)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('${u['maskedIdentifier']} (${u['role']})'),
                      subtitle: Text('Statut : ${u['status']}'),
                      trailing: u['role'] == 'ADMIN'
                          ? const Chip(label: Text('ADMIN'))
                          : TextButton(
                              onPressed: () => _toggleUserStatus(u),
                              child: Text(
                                u['status'] == 'BLOCKED' ? 'Réactiver' : 'Bloquer',
                                style: TextStyle(
                                  color: u['status'] == 'BLOCKED' ? p.checkinSuccess : p.urgentSosRed,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                  ),
                const SizedBox(height: 18),
                Text("Journal d'audit (${_auditLogs.length})", style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final Map<String, dynamic> a in _auditLogs.take(15))
                  Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      title: Text('${a['action']} • ${a['actorRole'] ?? ''}'),
                      subtitle: Text('${a['createdAt']}'),
                    ),
                  ),
                if (_fallbacks.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 18),
                  Text('Fallbacks WhatsApp / SMS / Email (${_fallbacks.length})',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  for (final Map<String, dynamic> m in _fallbacks)
                    Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        title: Text('${m['channel']} → ${m['destination']}'),
                        subtitle: Text('${m['safeBody']}'),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.title, required this.value, required this.color});

  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 13)),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ),
    );
  }
}
