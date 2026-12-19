import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/notification_stream_client.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import 'caregiver_adherence_report_screen.dart';
import 'caregiver_extensions_sheet.dart';
import 'caregiver_repository.dart';

/// Matches reference screen 12-caregiver-multi-senior-overview-fr.png.
class CaregiverOverviewScreen extends ConsumerStatefulWidget {
  const CaregiverOverviewScreen({super.key, this.onOpenAlerts});

  final VoidCallback? onOpenAlerts;

  @override
  ConsumerState<CaregiverOverviewScreen> createState() => _CaregiverOverviewScreenState();
}

class _CaregiverOverviewScreenState extends ConsumerState<CaregiverOverviewScreen> {
  List<LinkedSeniorSummary> _seniors = <LinkedSeniorSummary>[];
  String? _selectedSeniorId;
  CaregiverSeniorOverview? _overview;
  bool _loading = true;
  String? _error;
  CancelToken? _sseCancelToken;
  StreamSubscription<LiveNotificationEvent>? _sseSub;

  @override
  void initState() {
    super.initState();
    _loadSeniors();
    _connectLiveAlerts();
  }

  @override
  void dispose() {
    _sseCancelToken?.cancel();
    _sseSub?.cancel();
    super.dispose();
  }

  void _connectLiveAlerts() {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    if (!session.isAuthenticated || session.accessToken == null) return;
    _sseCancelToken = CancelToken();
    _sseSub = ref
        .read(notificationStreamClientProvider)
        .subscribe(session, cancelToken: _sseCancelToken)
        .listen((LiveNotificationEvent event) {
      if (!mounted || event.eventName != 'notification') return;
      final String? seniorId = _selectedSeniorId;
      if (seniorId != null) {
        unawaited(_loadOverview(seniorId));
      }
      final String title = event.data['title'] as String? ?? 'Alerte reçue';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('🔔 $title')));
    });
  }

  Future<void> _loadSeniors() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final List<LinkedSeniorSummary> list =
          await ref.read(caregiverRepositoryProvider).listLinkedSeniors(session);
      if (!mounted) return;
      final String? selected = list.isEmpty ? null : (_selectedSeniorId ?? list.first.seniorId);
      setState(() {
        _seniors = list;
        _selectedSeniorId = selected;
      });
      if (selected != null) {
        await _loadOverview(selected);
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible de charger les proches liés (backend :8080 inaccessible ?).';
        });
      }
    }
  }

  Future<void> _loadOverview(String seniorId) async {
    setState(() {
      _selectedSeniorId = seniorId;
      _loading = true;
      _error = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final CaregiverSeniorOverview data =
          await ref.read(caregiverRepositoryProvider).fetchOverview(session, seniorId);
      if (mounted) {
        setState(() {
          _overview = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible de charger cet aperçu.';
        });
      }
    }
  }

  Future<void> _acknowledgeAlert(String alertId) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    await ref.read(caregiverRepositoryProvider).acknowledgeAlert(session, alertId);
    if (_selectedSeniorId != null) {
      await _loadOverview(_selectedSeniorId!);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alerte acquittée — escalade stoppée ✓')),
      );
    }
  }

  Future<void> _acceptRequest(String requestId) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    await ref.read(caregiverRepositoryProvider).acceptAssistanceRequest(session, requestId);
    if (_selectedSeniorId != null) {
      await _loadOverview(_selectedSeniorId!);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Prise en charge confirmée — \"Je m'en occupe\" ✓")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AmanPalette p = Theme.of(context).brightness == Brightness.dark
        ? AmanPalette.dark
        : AmanPalette.light;
    final CaregiverSeniorOverview? overview = _overview;

    return Column(
      children: <Widget>[
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: p.brandPrimary,
            borderRadius: const BorderRadiusDirectional.only(
              bottomStart: Radius.circular(28),
              bottomEnd: Radius.circular(28),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Aman Senior', style: TextStyle(color: Colors.white70, fontSize: 14)),
                          Text(
                            'Mes proches',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          IconButton(
                            tooltip: 'Alertes',
                            onPressed: widget.onOpenAlerts,
                            icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 28),
                          ),
                          IconButton(
                            tooltip: 'Actualiser',
                            onPressed: _loadSeniors,
                            icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 26),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_seniors.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _seniors.map((LinkedSeniorSummary s) {
                          final bool active = s.seniorId == _selectedSeniorId;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: ChoiceChip(
                              label: Text(
                                s.seniorName.split(' ').take(2).join(' '),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: active ? p.brandPrimary : Colors.white,
                                ),
                              ),
                              selected: active,
                              selectedColor: Colors.white,
                              backgroundColor: Colors.white.withValues(alpha: 0.2),
                              side: BorderSide.none,
                              onSelected: (_) => _loadOverview(s.seniorId),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
                    )
                  : overview == null
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Aucun senior lié pour le moment. Utilisez l’onglet Liaison.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _loadOverview(overview.seniorId),
                          child: ListView(
                            padding: const EdgeInsetsDirectional.all(16),
                            children: <Widget>[
                              const CaregiverPinResetApprovalCard(),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: <Widget>[
                                  ActionChip(
                                    avatar: const Icon(Icons.donut_large_rounded, size: 18),
                                    label: const Text('Suivi & Régularité (7j/30j)'),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => CaregiverAdherenceReportScreen(
                                            seniorId: overview.seniorId,
                                            seniorName: overview.seniorName,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.pause_circle_outline_rounded, size: 18),
                                    label: const Text('Mode Pause'),
                                    onPressed: () {
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        builder: (_) => PauseModeSheet(seniorId: overview.seniorId),
                                      );
                                    },
                                  ),
                                  if (overview.grantedPermissions.canEditReminders)
                                    ActionChip(
                                      avatar: const Icon(Icons.add_alarm_rounded, size: 18),
                                      label: const Text('Planifier'),
                                      onPressed: () {
                                        showModalBottomSheet<void>(
                                          context: context,
                                          isScrollControlled: true,
                                          builder: (_) => CaregiverScheduleEditorSheet(
                                            seniorId: overview.seniorId,
                                            onSaved: () => _loadOverview(overview.seniorId),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (overview.openAlerts.isNotEmpty)
                                _OpenAlertsSection(
                                  alerts: overview.openAlerts,
                                  onAcknowledge: _acknowledgeAlert,
                                ),
                              if (overview.openAssistanceRequests.isNotEmpty)
                                _OpenRequestsSection(
                                  requests: overview.openAssistanceRequests,
                                  onAccept: _acceptRequest,
                                ),
                              if (overview.grantedPermissions.canViewCheckins)
                                _CheckinStatusCard(checkin: overview.todayCheckin)
                              else
                                const _MaskedPrivacyCard(title: 'Confirmation du jour'),
                              const SizedBox(height: 12),
                              if (overview.grantedPermissions.canViewMedications)
                                _MedicationsSummaryCard(
                                  summary: overview.todayDosesSummary,
                                  medications: overview.upcomingMedications ?? const <Map<String, dynamic>>[],
                                )
                              else
                                const _MaskedPrivacyCard(title: 'Médicaments'),
                              const SizedBox(height: 12),
                              if (overview.grantedPermissions.canViewAppointments)
                                _AppointmentsSummaryCard(
                                  appointments: overview.upcomingAppointments ?? const <Map<String, dynamic>>[],
                                )
                              else
                                const _MaskedPrivacyCard(title: 'Rendez-vous médicaux'),
                            ],
                          ),
                        ),
        ),
      ],
    );
  }
}

class _MaskedPrivacyCard extends StatelessWidget {
  const _MaskedPrivacyCard({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final AmanPalette p = AmanPalette.light;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CircleAvatar(
              backgroundColor: p.brandPrimary.withValues(alpha: 0.12),
              child: Icon(Icons.lock_outline_rounded, color: p.brandPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text(
                    "Non partagé — respect de l'espace personnel",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rassurer vos proches, sans surveillance',
                    style: TextStyle(color: p.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckinStatusCard extends StatelessWidget {
  const _CheckinStatusCard({required this.checkin});

  final Map<String, dynamic>? checkin;

  @override
  Widget build(BuildContext context) {
    final bool confirmed = checkin != null && checkin!['confirmed'] != false && checkin!.isNotEmpty;
    final String? mood = checkin?['mood'] as String?;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Chip(
              avatar: Icon(
                confirmed ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 18,
                color: confirmed ? AmanPalette.light.checkinSuccess : AmanPalette.light.warningAmber,
              ),
              label: const Text('Statut du jour'),
              backgroundColor: (confirmed ? AmanPalette.light.checkinSuccess : AmanPalette.light.warningAmber)
                  .withValues(alpha: 0.12),
              side: BorderSide.none,
            ),
            const SizedBox(height: 6),
            Text(
              confirmed ? 'Je vais bien — Confirmé ✓' : 'En attente de confirmation',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (mood != null)
              Text('Humeur : $mood', style: TextStyle(color: AmanPalette.light.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _MedicationsSummaryCard extends StatelessWidget {
  const _MedicationsSummaryCard({required this.summary, required this.medications});

  final Map<String, dynamic>? summary;
  final List<Map<String, dynamic>> medications;

  @override
  Widget build(BuildContext context) {
    final Object? taken = summary?['taken'] ?? 0;
    final Object? total = summary?['total'] ?? medications.length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Médicaments ($taken / $total prises)',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (medications.isEmpty)
              const Text('Aucun médicament planifié.')
            else
              for (final Map<String, dynamic> m in medications.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.medication_rounded, color: AmanPalette.light.brandPrimary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${m['name'] ?? 'Traitement'} ${m['dosageNote'] ?? ''}'.trim(),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (m['id'] != null)
                        IconButton(
                          tooltip: 'Historique conflits LWW',
                          icon: const Icon(Icons.history_rounded, size: 20),
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              builder: (_) => SizedBox(
                                height: 320,
                                child: ConflictRevisionsDrawer(medicationId: '${m['id']}'),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentsSummaryCard extends StatelessWidget {
  const _AppointmentsSummaryCard({required this.appointments});

  final List<Map<String, dynamic>> appointments;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Prochain rendez-vous', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (appointments.isEmpty)
              const Text('Aucun rendez-vous à venir.')
            else
              for (final Map<String, dynamic> a in appointments.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${a['title'] ?? a['doctorName'] ?? 'Rendez-vous'} — ${a['location'] ?? ''}',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _OpenAlertsSection extends StatelessWidget {
  const _OpenAlertsSection({required this.alerts, required this.onAcknowledge});

  final List<Map<String, dynamic>> alerts;
  final Future<void> Function(String alertId) onAcknowledge;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final Map<String, dynamic> alert in alerts) ...<Widget>[
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: AmanPalette.light.urgentSosRed.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    alert['title'] as String? ?? 'Alerte ${alert['alertType'] ?? ''}',
                    style: TextStyle(
                      color: AmanPalette.light.urgentSosRed,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (alert['body'] != null) Text(alert['body'] as String),
                  const SizedBox(height: 8),
                  if (alert['alertType'] == 'ABSENCE' && alert['id'] != null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AmanPalette.light.brandPrimary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => onAcknowledge(alert['id'] as String),
                      icon: const Icon(Icons.phone_rounded),
                      label: const Text("Je l'appelle"),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _OpenRequestsSection extends StatelessWidget {
  const _OpenRequestsSection({required this.requests, required this.onAccept});

  final List<Map<String, dynamic>> requests;
  final Future<void> Function(String requestId) onAccept;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final Map<String, dynamic> req in requests) ...<Widget>[
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    req['isSos'] == true
                        ? 'SOS URGENT'
                        : "Demande d'aide : ${req['category'] ?? ''}",
                    style: TextStyle(
                      color: req['isSos'] == true
                          ? AmanPalette.light.urgentSosRed
                          : AmanPalette.light.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (req['message'] != null) Text(req['message'] as String),
                  const SizedBox(height: 8),
                  if (req['status'] != 'ACCEPTEE' && req['id'] != null)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: req['isSos'] == true
                            ? AmanPalette.light.urgentSosRed
                            : AmanPalette.light.brandPrimary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => onAccept(req['id'] as String),
                      child: const Text("Je m'en occupe"),
                    )
                  else
                    Text(
                      "✓ Acceptée ${req['acceptedByName'] != null ? 'par ${req['acceptedByName']}' : ''}",
                      style: TextStyle(
                        color: AmanPalette.light.checkinSuccess,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
