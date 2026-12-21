import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';

/// Caregiver Pause Mode sheet (RF-3.4), PIN Reset Approval card (RF-1.5), and LWW Conflict drawer (RF-2.6).
class PauseModeSheet extends ConsumerStatefulWidget {
  const PauseModeSheet({
    super.key,
    required this.seniorId,
    this.isCurrentlyPaused = false,
    this.onUpdated,
  });

  final String seniorId;
  final bool isCurrentlyPaused;
  final VoidCallback? onUpdated;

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
        widget.onUpdated?.call();
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Droits insuffisants ou erreur réseau.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _endPause() async {
    setState(() => _saving = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      await api.dio.put<Map<String, dynamic>>(
        '/api/v1/seniors/${widget.seniorId}/wellbeing-settings',
        data: <String, Object?>{
          'seniorId': widget.seniorId,
          'pauseStart': null,
          'pauseEnd': null,
          'pauseReason': null,
        },
        options: api.authHeaders(session.accessToken),
      );
      if (mounted) {
        setState(() => _status = 'Mode Pause terminé ✓');
        widget.onUpdated?.call();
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
          if (widget.isCurrentlyPaused) ...<Widget>[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _saving ? null : _endPause,
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Reprendre le suivi normal'),
            ),
          ],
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

/// Caregiver remote schedule editor (screen 13 — requires canEditReminders == true).
class CaregiverScheduleEditorSheet extends ConsumerStatefulWidget {
  const CaregiverScheduleEditorSheet({
    super.key,
    required this.seniorId,
    this.onSaved,
  });

  final String seniorId;
  final VoidCallback? onSaved;

  @override
  ConsumerState<CaregiverScheduleEditorSheet> createState() =>
      _CaregiverScheduleEditorSheetState();
}

class _CaregiverScheduleEditorSheetState
    extends ConsumerState<CaregiverScheduleEditorSheet> {
  bool _isAppointment = false;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _detailCtrl = TextEditingController(text: '1 comprimé après le repas');
  final TextEditingController _timeCtrl = TextEditingController(text: '08:00');
  String _iconKey = 'TABLET_ROUND';
  bool _saving = false;
  String? _feedback;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _detailCtrl.dispose();
    _timeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _feedback = 'Veuillez renseigner un nom / motif.');
      return;
    }
    setState(() {
      _saving = true;
      _feedback = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    final DateTime now = DateTime.now().toUtc();
    try {
      if (_isAppointment) {
        await api.dio.post<Map<String, dynamic>>(
          '/api/v1/seniors/${widget.seniorId}/appointments',
          data: <String, Object?>{
            'scheduledAt': now.add(const Duration(days: 3)).toIso8601String(),
            'motif': _titleCtrl.text.trim(),
            'location': _detailCtrl.text.trim().isEmpty ? 'Cabinet médical' : _detailCtrl.text.trim(),
            'remindOffsetsMinutes': <int>[1440, 120],
          },
          options: api.authHeaders(session.accessToken),
        );
      } else {
        final String today =
            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        await api.dio.post<Map<String, dynamic>>(
          '/api/v1/seniors/${widget.seniorId}/medications',
          data: <String, Object?>{
            'name': _titleCtrl.text.trim(),
            'dosageNote': _detailCtrl.text.trim(),
            'formIconKey': _iconKey,
            'frequencyType': 'DAILY',
            'timesOfDay': <String>[_timeCtrl.text.trim().isEmpty ? '08:00' : _timeCtrl.text.trim()],
            'startDate': today,
            'notifyCaregiversOnMissed': true,
          },
          options: api.authHeaders(session.accessToken),
        );
      }
      widget.onSaved?.call();
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = "Impossible d'enregistrer (vérifiez la permission d'édition).";
        });
      }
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text('Planifier un rappel', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Médicament')),
                    selected: !_isAppointment,
                    onSelected: (_) => setState(() => _isAppointment = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Rendez-vous')),
                    selected: _isAppointment,
                    onSelected: (_) => setState(() => _isAppointment = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: _isAppointment ? 'Spécialiste / Motif (ex: Cardiologie)' : 'Nom du médicament',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _detailCtrl,
              decoration: InputDecoration(
                labelText: _isAppointment ? 'Lieu / Clinique' : 'Posologie / Note douce',
              ),
            ),
            if (!_isAppointment) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _timeCtrl,
                decoration: const InputDecoration(labelText: 'Heure quotidienne (HH:MM, Casablanca)'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: const <String>['TABLET_ROUND', 'CAPSULE', 'INHALER', 'DROPS']
                    .map((String k) => k)
                    .map((String key) {
                  return ChoiceChip(
                    label: Text(key.split('_').first),
                    selected: _iconKey == key,
                    onSelected: (_) => setState(() => _iconKey = key),
                  );
                }).toList(),
              ),
            ],
            if (_feedback != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(_feedback!, style: TextStyle(color: AmanPalette.light.urgentSosRed)),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AmanPalette.light.brandPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: const Text('Enregistrer pour le senior'),
            ),
          ],
        ),
      ),
    );
  }
}
