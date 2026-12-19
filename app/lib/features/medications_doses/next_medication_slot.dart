import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/local_alarm_engine.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/storage_sync/sync_and_storage_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/medication_form_icon.dart';
import 'schedule_repository.dart';
import 'senior_medications_list_screen.dart';

/// Isolated Senior Home Slot for FE-03 (zero edits to senior_shell.dart required).
class NextMedicationSlotCard extends ConsumerStatefulWidget {
  const NextMedicationSlotCard({super.key});

  @override
  ConsumerState<NextMedicationSlotCard> createState() => _NextMedicationSlotCardState();
}

class _NextMedicationSlotCardState extends ConsumerState<NextMedicationSlotCard> {
  MedicationModel? _nextMed;
  DoseEventModel? _nextDose;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  Future<void> _loadNext() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) return;
    try {
      final ScheduleSnapshot snap =
          await ref.read(scheduleRepositoryProvider).fetchSnapshot(session, seniorId);
      if (!mounted) return;
      final MedicationModel? med = snap.medications.isEmpty ? null : snap.medications.first;
      final DoseEventModel? dose = med == null
          ? null
          : snap.doses
              .where((DoseEventModel d) => d.medicationId == med.id)
              .cast<DoseEventModel?>()
              .firstWhere((DoseEventModel? d) => d != null && !d.isTaken, orElse: () => snap.doses.isEmpty ? null : snap.doses.first);
      setState(() {
        _nextMed = med;
        _nextDose = dose;
      });
      unawaited(
        ref.read(syncAndStorageEngineProvider).flushPendingMutations(
              ref.read(sessionAndApiEngineProvider).dio,
              session.accessToken,
            ),
      );
      final List<LocalReminderSlot> slots = snap.doses
          .where((DoseEventModel d) => !d.isTaken)
          .map((DoseEventModel d) {
            final MedicationModel? owner = snap.medications
                .cast<MedicationModel?>()
                .firstWhere((MedicationModel? m) => m?.id == d.medicationId, orElse: () => null);
            return LocalReminderSlot(
              slotId: d.id,
              scheduledAtUtc: d.scheduledAtUtc,
              kind: LocalReminderKind.medicationOrAppointment,
              title: owner == null ? 'Prise programmée' : '${owner.name} ${owner.dosageNote ?? ''}'.trim(),
            );
          })
          .toList();
      if (slots.isNotEmpty) {
        unawaited(ref.read(localAlarmEngineProvider).reconcileRollingSchedule(slots));
      }
    } catch (_) {
      // Offline resilient: card stays clean and navigable.
    }
  }

  Future<void> _markTaken() async {
    final DoseEventModel? dose = _nextDose;
    if (dose == null) return;
    unawaited(HapticFeedback.mediumImpact());
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final DoseEventModel updated = await ref.read(scheduleRepositoryProvider).markTaken(session, dose);
    if (!mounted) return;
    setState(() {
      _nextDose = updated;
      _statusMsg = 'Confirmé ✓';
    });
  }

  Future<void> _snooze() async {
    final DoseEventModel? dose = _nextDose;
    if (dose == null || dose.snoozeCount >= 2) return;
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final DoseEventModel updated = await ref.read(scheduleRepositoryProvider).snooze(session, dose);
      if (!mounted) return;
      setState(() {
        _nextDose = updated;
        _statusMsg = 'Rappel reporté (${updated.snoozeCount}/2)';
      });
    } catch (_) {
      if (mounted) setState(() => _statusMsg = 'Maximum 2 reports atteint.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSessionState session = ref.watch(authSessionStateProvider);
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final MedicationModel? med = _nextMed;
    final bool isTaken = _nextDose?.isTaken ?? false;
    final String timeLabel = med?.timesOfDay.firstOrNull ?? '08:00';

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: session.userId == null
            ? null
            : () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SeniorMedicationsListScreen(seniorId: session.userId!),
                  ),
                );
              },
        child: Padding(
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                isAr ? 'الدواء القادم' : 'Prochain médicament',
                style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  MedicationFormIcon(formIconKey: med?.formIconKey ?? 'TABLET_ROUND', taken: isTaken, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${med?.name ?? 'Simvastatine'} • $timeLabel',
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                        ),
                        if (med?.dosageNote != null)
                          Text(med!.dosageNote!, style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15)),
                      ],
                    ),
                  ),
                ],
              ),
              if (_statusMsg != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(_statusMsg!, style: TextStyle(color: AmanPalette.light.checkinSuccess, fontSize: 15, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 12),
              Builder(
                builder: (BuildContext context) {
                  final bool stackVertically = MediaQuery.textScalerOf(context).scale(18) >= 26;
                  final Widget listenBtn = OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      ref.read(voiceA11yEngineProvider).speakReminder(
                            '${med?.name ?? 'Simvastatine'} $timeLabel',
                            locale: locale,
                          );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('🔊 ${med?.name ?? 'Simvastatine'} • $timeLabel')),
                      );
                    },
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(isAr ? 'استماع' : 'Écouter', style: const TextStyle(fontWeight: FontWeight.w700)),
                  );
                  final Widget takenBtn = ElevatedButton.icon(
                    key: const Key('next_med_mark_taken_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isTaken ? AmanPalette.light.borderSubtle : AmanPalette.light.checkinSuccess,
                      foregroundColor: isTaken ? AmanPalette.light.textPrimary : Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: isTaken ? null : _markTaken,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      isAr ? 'خذيتو' : (isTaken ? 'Pris ✓' : 'Pris'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                  if (stackVertically) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        listenBtn,
                        const SizedBox(height: 10),
                        takenBtn,
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(child: listenBtn),
                      const SizedBox(width: 10),
                      Expanded(child: takenBtn),
                    ],
                  );
                },
              ),
              if (!isTaken && _nextDose != null && _nextDose!.snoozeCount < 2) ...<Widget>[
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AmanPalette.light.warningAmber, minimumSize: const Size(48, 48)),
                    onPressed: _snooze,
                    icon: const Icon(Icons.snooze_rounded, size: 18),
                    label: Text('Reporter 10 min (${_nextDose!.snoozeCount}/2)', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
