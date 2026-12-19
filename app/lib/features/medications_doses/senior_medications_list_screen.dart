import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/casablanca_schedule_calculator.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/medication_form_icon.dart';
import '../../design_system/senior_scaffold.dart';
import 'schedule_repository.dart';

class SeniorMedicationsListScreen extends ConsumerStatefulWidget {
  const SeniorMedicationsListScreen({super.key, required this.seniorId});

  final String seniorId;

  @override
  ConsumerState<SeniorMedicationsListScreen> createState() => _SeniorMedicationsListScreenState();
}

class _SeniorMedicationsListScreenState extends ConsumerState<SeniorMedicationsListScreen> {
  ScheduleSnapshot? _snapshot;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      final ScheduleSnapshot snap =
          await ref.read(scheduleRepositoryProvider).fetchSnapshot(session, widget.seniorId);
      if (mounted) setState(() => _snapshot = snap);
    } catch (_) {
      if (mounted) setState(() => _error = 'Planning hors-ligne ou serveur indisponible.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markTaken(DoseEventModel dose) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    await ref.read(scheduleRepositoryProvider).markTaken(session, dose);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return SeniorScaffold(
      title: 'Mes médicaments & RDV',
      subtitle: 'Planning doux et clair',
      showHomeButton: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(fontSize: 18)))
              : ListView(
                  padding: const EdgeInsetsDirectional.all(16),
                  children: <Widget>[
                    if ((_snapshot?.medications ?? <MedicationModel>[]).any((MedicationModel m) => m.lastModifiedByCaregiver))
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsetsDirectional.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFF3B82F6)),
                        ),
                        child: const Row(
                          children: <Widget>[
                            Icon(Icons.info_outline_rounded, color: Color(0xFF1E3A8A)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Modifié par un proche autorisé',
                                style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ...(_snapshot?.medications ?? <MedicationModel>[]).map((MedicationModel med) {
                      final DoseEventModel? nextDose = _snapshot?.doses
                          .where((DoseEventModel d) => d.medicationId == med.id)
                          .cast<DoseEventModel?>()
                          .firstWhere((DoseEventModel? d) => d != null, orElse: () => null);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.all(14),
                          child: Row(
                            children: <Widget>[
                              MedicationFormIcon(formIconKey: med.formIconKey, taken: nextDose?.isTaken ?? false),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(med.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                                    if (med.dosageNote != null)
                                      Text(med.dosageNote!, style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15)),
                                    Text('Horaires : ${med.timesOfDay.join(' • ')}', style: const TextStyle(fontSize: 15)),
                                  ],
                                ),
                              ),
                              if (nextDose != null && !nextDose.isTaken)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AmanPalette.light.checkinSuccess,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(88, 48),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  onPressed: () => _markTaken(nextDose),
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: const Text('Pris'),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                    const Text('Prochains rendez-vous', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    if ((_snapshot?.appointments ?? <AppointmentModel>[]).isEmpty)
                      const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Aucun rendez-vous à venir.')))
                    else
                      ...(_snapshot?.appointments ?? <AppointmentModel>[]).map((AppointmentModel a) {
                        final local = CasablancaScheduleCalculator.toLocalWallClock(a.scheduledAtUtc);
                        final String dateLabel =
                            '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} • ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                        return Card(
                          color: const Color(0xFFF0FDFA),
                          child: ListTile(
                            leading: Icon(Icons.medical_services_outlined, color: AmanPalette.light.brandPrimary, size: 30),
                            title: Text(a.motif, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                            subtitle: Text('${a.location} • $dateLabel'),
                          ),
                        );
                      }),
                  ],
                ),
    );
  }
}
