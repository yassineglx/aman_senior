import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/casablanca_schedule_calculator.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/medication_form_icon.dart';
import '../../design_system/senior_scaffold.dart';
import 'appointment_form_screen.dart';
import 'medication_form_screen.dart';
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

  Future<void> _openMedicationForm({MedicationModel? existing}) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MedicationFormScreen(
          seniorId: widget.seniorId,
          existing: existing,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
  }

  Future<void> _openAppointmentForm({AppointmentModel? existing}) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AppointmentFormScreen(
          seniorId: widget.seniorId,
          existing: existing,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
  }

  void _showMedicationDetail(MedicationModel med, DoseEventModel? nextDose) {
    final Locale locale = ref.read(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final AmanPalette p = Theme.of(context).brightness == Brightness.dark
        ? AmanPalette.dark
        : AmanPalette.light;
    final String spoken = <String>[
      med.name,
      if (med.dosageNote != null && med.dosageNote!.isNotEmpty) med.dosageNote!,
      if (med.optionalNote != null && med.optionalNote!.isNotEmpty) med.optionalNote!,
      '${isAr ? 'الأوقات' : 'Horaires'} : ${med.timesOfDay.join(", ")}',
    ].join('. ');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      MedicationFormIcon(
                        formIconKey: med.formIconKey,
                        taken: nextDose?.isTaken ?? false,
                        size: 56,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(med.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                            if (med.dosageNote != null && med.dosageNote!.isNotEmpty)
                              Text(med.dosageNote!, style: TextStyle(color: p.textSecondary, fontSize: 16)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (med.optionalNote != null && med.optionalNote!.isNotEmpty) ...<Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.all(14),
                      decoration: BoxDecoration(
                        color: p.brandPrimary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isAr ? 'طريقة الاستعمال :' : 'Instructions d’utilisation :',
                            style: TextStyle(
                              color: p.brandPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            med.optionalNote!,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    '${isAr ? 'الأوقات' : 'Horaires'} : ${med.timesOfDay.join(" • ")}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  if (med.startDate != null)
                    Text(
                      '${isAr ? 'من' : 'Depuis'} ${med.startDate}'
                      '${med.endDate != null ? ' ${isAr ? 'إلى' : 'au'} ${med.endDate}' : ''}',
                      style: TextStyle(color: p.textSecondary, fontSize: 15),
                    ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    key: const Key('med_detail_listen_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.brandPrimary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () {
                      unawaited(ref.read(voiceA11yEngineProvider).speakReminder(spoken, locale: locale));
                    },
                    icon: const Icon(Icons.volume_up_rounded, size: 26),
                    label: Text(
                      isAr ? 'الاستماع إلى الإرشادات' : 'Écouter les instructions',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _openMedicationForm(existing: med);
                    },
                    icon: const Icon(Icons.edit_rounded),
                    label: Text(isAr ? 'تعديل هذا الدواء' : 'Modifier ce médicament'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final List<MedicationModel> meds = _snapshot?.medications ?? const <MedicationModel>[];
    final List<AppointmentModel> appts = _snapshot?.appointments ?? const <AppointmentModel>[];

    return SeniorScaffold(
      title: isAr ? 'أدويتي ومواعيدي' : 'Mes médicaments & RDV',
      subtitle: isAr ? 'برنامج واضح ومريح' : 'Planning doux et clair',
      showHomeButton: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(fontSize: 18)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsetsDirectional.all(16),
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AmanPalette.light.brandPrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: () => _openMedicationForm(),
                            icon: const Icon(Icons.add_rounded),
                            label: Text(isAr ? 'إضافة دواء' : 'Ajouter un médicament'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: () => _openAppointmentForm(),
                            icon: const Icon(Icons.event_rounded),
                            label: Text(isAr ? 'إضافة موعد' : 'Ajouter un RDV'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (meds.any((MedicationModel m) => m.lastModifiedByCaregiver))
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsetsDirectional.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFF3B82F6)),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.info_outline_rounded, color: Color(0xFF1E3A8A)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isAr ? 'تم التعديل من طرف قريب مصرح له' : 'Modifié par un proche autorisé',
                                  style: const TextStyle(
                                    color: Color(0xFF1E3A8A),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (meds.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              isAr ? 'لا يوجد أي دواء مسجل حالياً.' : 'Aucun médicament planifié.',
                              style: const TextStyle(fontSize: 17),
                            ),
                          ),
                        )
                      else
                        ...meds.map((MedicationModel med) {
                          final List<DoseEventModel> medDoses = (_snapshot?.doses ?? const <DoseEventModel>[])
                              .where((DoseEventModel d) => d.medicationId == med.id)
                              .toList();
                          final DoseEventModel? nextDose = medDoses
                              .cast<DoseEventModel?>()
                              .firstWhere(
                                (DoseEventModel? d) => d != null && !d.isTaken,
                                orElse: () => medDoses.isEmpty ? null : medDoses.first,
                              );
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: () => _showMedicationDetail(med, nextDose),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.all(14),
                                child: Row(
                                  children: <Widget>[
                                    MedicationFormIcon(
                                      formIconKey: med.formIconKey,
                                      taken: nextDose?.isTaken ?? false,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            med.name,
                                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                                          ),
                                          if (med.dosageNote != null && med.dosageNote!.isNotEmpty)
                                            Text(
                                              med.dosageNote!,
                                              style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15),
                                            ),
                                          if (med.optionalNote != null && med.optionalNote!.isNotEmpty)
                                            Text(
                                              med.optionalNote!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
                                            ),
                                          Text(
                                            '${isAr ? 'الأوقات' : 'Horaires'} : ${med.timesOfDay.join(' • ')}',
                                            style: const TextStyle(fontSize: 15),
                                          ),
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
                                        label: Text(isAr ? 'خذيتو' : 'Pris'),
                                      )
                                    else
                                      const Icon(Icons.chevron_right_rounded, size: 28),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 12),
                      Text(
                        isAr ? 'المواعيد الطبية القادمة' : 'Prochains rendez-vous',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      if (appts.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(isAr ? 'لا يوجد أي موعد قادم.' : 'Aucun rendez-vous à venir.'),
                          ),
                        )
                      else
                        ...appts.map((AppointmentModel a) {
                          final local = CasablancaScheduleCalculator.toLocalWallClock(a.scheduledAtUtc);
                          final String dateLabel =
                              '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} • ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                          return Card(
                            color: const Color(0xFFF0FDFA),
                            child: ListTile(
                              leading: Icon(Icons.medical_services_outlined, color: AmanPalette.light.brandPrimary, size: 30),
                              title: Text(a.motif, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                              subtitle: Text('${a.location} • $dateLabel'),
                              onTap: () => _openAppointmentForm(existing: a),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}
