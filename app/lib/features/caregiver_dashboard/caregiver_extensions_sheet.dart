import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';

/// Caregiver Pause Mode sheet (RF-3.4), PIN Reset Approval card (RF-1.5), and LWW Conflict drawer (RF-2.6).
class PauseModeSheet extends ConsumerStatefulWidget {
  const PauseModeSheet({super.key, required this.seniorId});

  final String seniorId;

  @override
  ConsumerState<PauseModeSheet> createState() => _PauseModeSheetState();
}

class _PauseModeSheetState extends ConsumerState<PauseModeSheet> {
  final TextEditingController _reasonCtrl = TextEditingController(text: 'Voyage en famille');
  int _days = 3;
  bool _saving = false;
  String? _status;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _activatePause() async {
    setState(() => _saving = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    final DateTime now = DateTime.now().toUtc();
    try {
      await api.dio.put<Map<String, dynamic>>(
        '/api/v1/seniors/${widget.seniorId}/wellbeing-settings',
        data: <String, Object?>{
          'seniorId': widget.seniorId,
          'pauseStart': now.toIso8601String(),
          'pauseEnd': now.add(Duration(days: _days)).toIso8601String(),
          'pauseReason': _reasonCtrl.text.trim(),
        },
        options: api.authHeaders(session.accessToken),
      );
      if (mounted) {
        setState(() => _status = 'Mode Pause activé pour $_days jours ✓');
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Droits insuffisants ou erreur réseau.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text('Mode Pause (absence temporaire)', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
            controller: _reasonCtrl,
            decoration: const InputDecoration(labelText: 'Motif (voyage, visite...)'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: <int>[1, 3, 7].map((int d) {
              return ChoiceChip(
                label: Text('$d j'),
                selected: _days == d,
                onSelected: (_) => setState(() => _days = d),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AmanPalette.light.brandPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _saving ? null : _activatePause,
            icon: const Icon(Icons.pause_circle_outline_rounded),
            label: const Text('Activer la pause'),
          ),
          if (_status != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_status!, style: TextStyle(color: AmanPalette.light.checkinSuccess, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}

class CaregiverPinResetApprovalCard extends ConsumerStatefulWidget {
  const CaregiverPinResetApprovalCard({super.key});

  @override
  ConsumerState<CaregiverPinResetApprovalCard> createState() =>
      _CaregiverPinResetApprovalCardState();
}

class _CaregiverPinResetApprovalCardState
    extends ConsumerState<CaregiverPinResetApprovalCard> {
  List<Map<String, dynamic>> _pending = const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<dynamic> res = await api.dio.get<dynamic>(
        '/api/v1/auth/pin-reset/pending',
        options: api.authHeaders(session.accessToken),
      );
      if (mounted && res.data is List<dynamic>) {
        setState(() {
          _pending = (res.data as List<dynamic>)
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
              .toList();
        });
      }
    } catch (_) {
      // Optional card stays hidden offline.
    }
  }

  Future<void> _approve(String requestId) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    await api.dio.post<void>(
      '/api/v1/auth/pin-reset/$requestId/approve',
      options: api.authHeaders(session.accessToken),
    );
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nouveau code PIN approuvé ✓ Anciennes sessions révoquées.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_pending.isEmpty) return const SizedBox.shrink();
    return Column(
      children: _pending.map((Map<String, dynamic> req) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: AmanPalette.light.warningAmber.withValues(alpha: 0.12),
          child: ListTile(
            title: Text('Réinitialisation PIN — ${req['seniorName'] ?? 'Senior'}'),
            subtitle: const Text('Appelez le senior avant de valider.'),
            trailing: ElevatedButton(
              onPressed: () => _approve(req['requestId'] as String),
              child: const Text('Approuver'),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class ConflictRevisionsDrawer extends ConsumerStatefulWidget {
  const ConflictRevisionsDrawer({super.key, required this.medicationId});

  final String medicationId;

  @override
  ConsumerState<ConflictRevisionsDrawer> createState() => _ConflictRevisionsDrawerState();
}

class _ConflictRevisionsDrawerState extends ConsumerState<ConflictRevisionsDrawer> {
  List<Map<String, dynamic>> _revs = const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<dynamic> res = await api.dio.get<dynamic>(
        '/api/v1/medications/${widget.medicationId}/revisions',
        options: api.authHeaders(session.accessToken),
      );
      if (mounted && res.data is List<dynamic>) {
        setState(() {
          _revs = (res.data as List<dynamic>)
              .whereType<Map<dynamic, dynamic>>()
              .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
              .toList();
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const Text('Historique des conflits (LWW)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (_revs.isEmpty)
          const Text('Aucun conflit détecté sur ce médicament.')
        else
          for (final Map<String, dynamic> r in _revs)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('v${r['version']} — ${r['reason']}'),
                subtitle: Text('Horodatage borné : ${r['effectiveClientUpdatedAt']}'),
              ),
            ),
      ],
    );
  }
}
