import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/casablanca_schedule_calculator.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import '../../design_system/medication_form_icon.dart';
import '../medications_doses/appointment_form_screen.dart';
import '../medications_doses/medication_form_screen.dart';
import '../medications_doses/schedule_repository.dart';
import 'caregiver_extensions_sheet.dart';

/// Dedicated Caregiver screen to view, describe, add, edit, and archive a senior's
/// medications and medical appointments while strictly respecting granted permissions.
class CaregiverScheduleManagementScreen extends ConsumerStatefulWidget {
  const CaregiverScheduleManagementScreen({
    super.key,
    required this.seniorId,
    required this.seniorName,
    required this.canEditReminders,
    required this.canViewMedications,
    required this.canViewAppointments,
  });

  final String seniorId;
  final String seniorName;
  final bool canEditReminders;
  final bool canViewMedications;
  final bool canViewAppointments;

  @override
  ConsumerState<CaregiverScheduleManagementScreen> createState() =>
      _CaregiverScheduleManagementScreenState();
}

class _CaregiverScheduleManagementScreenState
    extends ConsumerState<CaregiverScheduleManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<MedicationModel> _meds = const <MedicationModel>[];
  List<AppointmentModel> _appts = const <AppointmentModel>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final ScheduleRepository repo = ref.read(scheduleRepositoryProvider);
    try {
      final List<MedicationModel> meds = widget.canViewMedications
          ? await repo.fetchMedications(session, widget.seniorId)
          : const <MedicationModel>[];
      final List<AppointmentModel> appts = widget.canViewAppointments
          ? await repo.fetchAppointments(session, widget.seniorId)
          : const <AppointmentModel>[];
      if (!mounted) return;
      setState(() {
        _meds = meds;
        _appts = appts;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible de charger le planning de ce proche.';
        });
      }
    }
  }

  Future<void> _openMedForm({MedicationModel? existing}) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MedicationFormScreen(
          seniorId: widget.seniorId,
          seniorName: widget.seniorName,
          existing: existing,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
  }

  Future<void> _openApptForm({AppointmentModel? existing}) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AppointmentFormScreen(
          seniorId: widget.seniorId,
          seniorName: widget.seniorName,
          existing: existing,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
  }

  Future<void> _archiveMed(MedicationModel med) async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool ok = await BinaryConfirmDialog.show(
      context,
      title: isAr ? 'أرشفة ${med.name}؟' : 'Archiver ${med.name} ?',
      message: isAr
          ? 'سيتم إيقاف التذكيرات المستقبلية لهذا الدواء.'
          : 'Les rappels futurs de ce médicament seront désactivés.',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      await ref.read(scheduleRepositoryProvider).deleteMedication(session, med.id);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذرت الأرشفة (تحقق من صلاحية التعديل أو الاتصال).'
                  : "Impossible d'archiver (vérifiez la permission d'édition ou la connexion).",
            ),
          ),
        );
      }
    }
  }

  String _frequencySummary(MedicationModel med, bool isAr) {
    return switch (med.frequencyType) {
      'SPECIFIC_DAYS' => isAr
          ? 'أيام محددة (${med.daysOfWeek.join(", ")})'
          : 'Jours précis (${med.daysOfWeek.join(", ")})',
      'INTERVAL_HOURS' => isAr
          ? 'كل ${med.intervalHours ?? 8} ساعات'
          : 'Toutes les ${med.intervalHours ?? 8}h',
      _ => isAr ? 'كل يوم' : 'Tous les jours',
    };
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AmanPalette p = isDark ? AmanPalette.dark : AmanPalette.light;
    final bool onMedTab = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isAr
              ? 'الأدوية والمواعيد — ${widget.seniorName}'
              : 'Médicaments & RDV — ${widget.seniorName.split(' ').take(2).join(' ')}',
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: <Tab>[
            Tab(icon: const Icon(Icons.medication_rounded), text: isAr ? 'الأدوية' : 'Médicaments'),
            Tab(icon: const Icon(Icons.event_note_rounded), text: isAr ? 'المواعيد' : 'Rendez-vous'),
          ],
        ),
      ),
      floatingActionButton: !widget.canEditReminders
          ? null
          : FloatingActionButton.extended(
              key: onMedTab ? const Key('caregiver_add_med_fab') : const Key('caregiver_add_appt_fab'),
              backgroundColor: p.brandPrimary,
              foregroundColor: Colors.white,
              onPressed: onMedTab ? () => _openMedForm() : () => _openApptForm(),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                onMedTab
                    ? (isAr ? 'إضافة دواء' : 'Ajouter un médicament')
                    : (isAr ? 'إضافة موعد' : 'Ajouter un RDV'),
              ),
            ),
      body: Column(
        children: <Widget>[
          if (!widget.canEditReminders)
            Container(
              key: const Key('caregiver_edit_locked_banner'),
              width: double.infinity,
              padding: const EdgeInsetsDirectional.all(12),
              color: p.warningAmber.withValues(alpha: 0.14),
              child: Row(
                children: <Widget>[
                  Icon(Icons.lock_outline_rounded, color: p.warningAmber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'عرض فقط — اطلب من المسن تفعيل صلاحية «تعديل التذكيرات» في إعدادات الأقارب.'
                          : 'Lecture seule — demandez au senior d’activer « Modifier les rappels » dans Mes proches.',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!))
                    : TabBarView(
                        controller: _tabController,
                        children: <Widget>[
                          _buildMedicationsTab(p, isAr),
                          _buildAppointmentsTab(p, isAr),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationsTab(AmanPalette p, bool isAr) {
    if (!widget.canViewMedications) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isAr
                ? 'الأدوية غير مشاركة — احترام الخصوصية.'
                : "Médicaments non partagés — respect de l'espace personnel.",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    if (_meds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.medication_outlined, size: 52, color: p.textSecondary),
              const SizedBox(height: 10),
              Text(
                isAr ? 'لا يوجد أي دواء مسجل حالياً.' : 'Aucun médicament décrit pour le moment.',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 96),
        itemCount: _meds.length,
        itemBuilder: (BuildContext context, int index) {
          final MedicationModel m = _meds[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      MedicationFormIcon(formIconKey: m.formIconKey, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(m.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                            if (m.dosageNote != null && m.dosageNote!.isNotEmpty)
                              Text(m.dosageNote!, style: TextStyle(color: p.textSecondary, fontSize: 15)),
                            const SizedBox(height: 4),
                            Text(
                              '${_frequencySummary(m, isAr)} • ${m.timesOfDay.join(" • ")}',
                              style: TextStyle(color: p.brandPrimary, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (m.optionalNote != null && m.optionalNote!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsetsDirectional.all(10),
                      decoration: BoxDecoration(
                        color: p.brandPrimary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        m.optionalNote!,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      if (widget.canEditReminders)
                        OutlinedButton.icon(
                          onPressed: () => _openMedForm(existing: m),
                          icon: const Icon(Icons.edit_rounded, size: 18),
                          label: Text(isAr ? 'تعديل' : 'Modifier'),
                        ),
                      if (widget.canEditReminders)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: p.urgentSosRed),
                          onPressed: () => _archiveMed(m),
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: Text(isAr ? 'أرشفة' : 'Archiver'),
                        ),
                      TextButton.icon(
                        onPressed: () {
                          showModalBottomSheet<void>(
                            context: context,
                            builder: (_) => SizedBox(
                              height: 320,
                              child: ConflictRevisionsDrawer(medicationId: m.id),
                            ),
                          );
                        },
                        icon: const Icon(Icons.history_rounded, size: 18),
                        label: Text('v${m.version}'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppointmentsTab(AmanPalette p, bool isAr) {
    if (!widget.canViewAppointments) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isAr
                ? 'المواعيد غير مشاركة — احترام الخصوصية.'
                : "Rendez-vous non partagés — respect de l'espace personnel.",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    if (_appts.isEmpty) {
      return Center(
        child: Text(isAr ? 'لا يوجد أي موعد قادم.' : 'Aucun rendez-vous planifié.'),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 96),
        itemCount: _appts.length,
        itemBuilder: (BuildContext context, int index) {
          final AppointmentModel a = _appts[index];
          final local = CasablancaScheduleCalculator.toLocalWallClock(a.scheduledAtUtc);
          final String when =
              '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} • '
              '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding: const EdgeInsetsDirectional.all(14),
              leading: CircleAvatar(
                backgroundColor: p.brandPrimary.withValues(alpha: 0.12),
                child: Icon(Icons.medical_services_outlined, color: p.brandPrimary),
              ),
              title: Text(a.motif, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              subtitle: Text('${a.location}\n$when • ${a.status}'),
              isThreeLine: true,
              trailing: widget.canEditReminders
                  ? IconButton(
                      tooltip: isAr ? 'تعديل' : 'Modifier',
                      onPressed: () => _openApptForm(existing: a),
                      icon: const Icon(Icons.edit_rounded),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}
