import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/casablanca_schedule_calculator.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import 'schedule_repository.dart';

/// Full create/edit Medical Appointment form with real date/time pickers & Casablanca wall clock.
class AppointmentFormScreen extends ConsumerStatefulWidget {
  const AppointmentFormScreen({
    super.key,
    required this.seniorId,
    this.existing,
    this.seniorName,
  });

  final String seniorId;
  final AppointmentModel? existing;
  final String? seniorName;

  @override
  ConsumerState<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends ConsumerState<AppointmentFormScreen> {
  late final TextEditingController _motifCtrl;
  late final TextEditingController _locationCtrl;
  late DateTime _date;
  late TimeOfDay _time;
  late Set<int> _offsets;
  late String _status;
  late int _currentVersion;
  bool _saving = false;
  bool _conflictDetected = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final AppointmentModel? a = widget.existing;
    _currentVersion = a?.version ?? 1;
    _motifCtrl = TextEditingController(text: a?.motif ?? '');
    _locationCtrl = TextEditingController(text: a?.location ?? '');
    if (a != null) {
      final local = CasablancaScheduleCalculator.toLocalWallClock(a.scheduledAtUtc);
      _date = DateTime(local.year, local.month, local.day);
      _time = TimeOfDay(hour: local.hour, minute: local.minute);
      _offsets = Set<int>.from(a.remindOffsetsMinutes);
      _status = a.status;
    } else {
      final DateTime d = DateTime.now().add(const Duration(days: 2));
      _date = DateTime(d.year, d.month, d.day);
      _time = const TimeOfDay(hour: 10, minute: 0);
      _offsets = <int>{1440, 120};
      _status = 'PLANIFIE';
    }
  }

  @override
  void dispose() {
    _motifCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    if (_motifCtrl.text.trim().isEmpty || _locationCtrl.text.trim().isEmpty) {
      setState(() {
        _error = isAr
            ? 'يرجى إدخال سبب الموعد والمكان.'
            : 'Le motif et le lieu du rendez-vous sont obligatoires.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final DateTime scheduledUtc = CasablancaScheduleCalculator.resolveLocalWallClockToUtc(
      year: _date.year,
      month: _date.month,
      day: _date.day,
      hour: _time.hour,
      minute: _time.minute,
    );
    final List<int> sortedOffsets = (_offsets.isEmpty ? <int>{1440, 120} : _offsets).toList()
      ..sort((int a, int b) => b.compareTo(a));
    final AppointmentUpsertInput input = AppointmentUpsertInput(
      scheduledAtUtc: scheduledUtc,
      motif: _motifCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      remindOffsetsMinutes: sortedOffsets,
      status: _status,
    );

    final AuthSessionState session = ref.read(authSessionStateProvider);
    final ScheduleRepository repo = ref.read(scheduleRepositoryProvider);
    try {
      if (_isEditing) {
        final AppointmentModel saved = await repo.updateAppointment(
          session,
          widget.existing!.id,
          input,
          expectedVersion: _currentVersion,
        );
        if (!mounted) return;
        if (saved.conflictDetected) {
          setState(() {
            _saving = false;
            _conflictDetected = true;
            _currentVersion = saved.version;
          });
          return;
        }
      } else {
        await repo.createAppointment(session, widget.seniorId, input);
      }
      if (mounted) Navigator.of(context).pop<bool>(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = isAr
              ? 'تعذر حفظ الموعد (تحقق من الصلاحيات).'
              : "Impossible d'enregistrer ce rendez-vous (vérifiez la permission d'édition).";
        });
      }
    }
  }

  Future<void> _cancelAppointment() async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool ok = await BinaryConfirmDialog.show(
      context,
      title: isAr ? 'إلغاء هذا الموعد؟' : 'Annuler ce rendez-vous ?',
      message: isAr ? 'سيتم وضع علامة ملغى على هذا الموعد.' : 'Ce rendez-vous sera marqué comme annulé.',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      await ref.read(scheduleRepositoryProvider).cancelAppointment(session, widget.existing!.id);
      if (mounted) Navigator.of(context).pop<bool>(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = isAr ? 'تعذر الإلغاء.' : "Impossible d'annuler ce rendez-vous.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AmanPalette p = isDark ? AmanPalette.dark : AmanPalette.light;
    final String dateText =
        '${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}';
    final String timeText =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

    return PopScope<bool>(
      canPop: !_conflictDetected,
      onPopInvokedWithResult: (bool didPop, bool? _) {
        if (!didPop && _conflictDetected) {
          Navigator.of(context).pop<bool>(true);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? (isAr ? 'تعديل الموعد الطبي' : 'Modifier le rendez-vous')
              : (isAr ? 'إضافة موعد طبي' : 'Planifier un rendez-vous'),
        ),
        actions: <Widget>[
          if (_isEditing)
            IconButton(
              tooltip: isAr ? 'إلغاء الموعد' : 'Annuler le RDV',
              onPressed: _saving ? null : _cancelAppointment,
              icon: Icon(Icons.event_busy_rounded, color: p.urgentSosRed),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: <Widget>[
          if (_conflictDetected)
            Card(
              color: p.warningAmber.withValues(alpha: 0.14),
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(14),
                child: Text(
                  isAr
                      ? 'تم اكتشاف تعديل متزامن (LWW) — يمكنك حفظ التعديلات مجدداً أو الرجوع.'
                      : 'Modification concurrente détectée (LWW) — la version la plus récente a été conservée.',
                  style: TextStyle(color: p.warningAmber, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: const Key('appt_motif_field'),
                    controller: _motifCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'التخصص أو سبب الموعد *' : 'Spécialiste / Motif *',
                      hintText: isAr ? 'مثال : طبيب القلب' : 'Ex : Contrôle cardiologie',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('appt_location_field'),
                    controller: _locationCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'المكان / العيادة *' : 'Lieu / Clinique *',
                      hintText: isAr ? 'مثال : مستشفى ابن رشد' : 'Ex : CHU Ibn Rochd — Casablanca',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_month_rounded),
                          label: Text(dateText),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                          onPressed: _pickTime,
                          icon: const Icon(Icons.schedule_rounded),
                          label: Text(timeText),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isAr ? 'التذكيرات المسبقة :' : 'Rappels avant le rendez-vous :',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <(int, String, String)>[
                      (1440, '24h avant', 'قبل 24 ساعة'),
                      (120, '2h avant', 'قبل ساعتين'),
                      (30, '30 min avant', 'قبل 30 دقيقة'),
                    ].map(((int, String, String) opt) {
                      return FilterChip(
                        label: Text(isAr ? opt.$3 : opt.$2),
                        selected: _offsets.contains(opt.$1),
                        onSelected: (bool v) {
                          setState(() {
                            if (v) {
                              _offsets.add(opt.$1);
                            } else {
                              _offsets.remove(opt.$1);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (_isEditing) ...<Widget>[
                    const SizedBox(height: 14),
                    Text(
                      isAr ? 'حالة الموعد :' : 'Statut :',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <String>['PLANIFIE', 'HONORE', 'ANNULE'].map((String s) {
                        return ChoiceChip(
                          label: Text(s),
                          selected: _status == s,
                          onSelected: (_) => setState(() => _status = s),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: p.urgentSosRed, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 18),
          ElevatedButton.icon(
            key: const Key('appt_form_save_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: p.brandPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_rounded),
            label: Text(
              isAr ? 'حفظ الموعد' : 'Enregistrer le rendez-vous',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
