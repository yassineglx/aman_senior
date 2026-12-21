import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import '../../design_system/medication_form_icon.dart';
import '../caregiver_dashboard/caregiver_extensions_sheet.dart';
import 'schedule_repository.dart';

class _MedFormOption {
  const _MedFormOption(this.key, this.labelFr, this.labelAr);
  final String key;
  final String labelFr;
  final String labelAr;
}

const List<_MedFormOption> _kMedFormOptions = <_MedFormOption>[
  _MedFormOption('TABLET_ROUND', 'Comprimé', 'قرص دائري'),
  _MedFormOption('PILL_OVAL', 'Comprimé ovale', 'قرص بيضاوي'),
  _MedFormOption('CAPSULE', 'Gélule', 'كبسولة'),
  _MedFormOption('INHALER', 'Inhalateur', 'بخاخ'),
  _MedFormOption('DROPS', 'Gouttes', 'قطرات'),
  _MedFormOption('INJECTION', 'Injection', 'حقنة'),
  _MedFormOption('PATCH', 'Patch', 'لصقة'),
];

const List<(int, String, String)> _kWeekDays = <(int, String, String)>[
  (1, 'Lun', 'إثن'),
  (2, 'Mar', 'ثلا'),
  (3, 'Mer', 'أرب'),
  (4, 'Jeu', 'خمي'),
  (5, 'Ven', 'جمع'),
  (6, 'Sam', 'سبت'),
  (7, 'Dim', 'أحد'),
];

/// Full create/edit Medication description & schedule form for both Caregivers and Seniors.
class MedicationFormScreen extends ConsumerStatefulWidget {
  const MedicationFormScreen({
    super.key,
    required this.seniorId,
    this.existing,
    this.seniorName,
  });

  final String seniorId;
  final MedicationModel? existing;
  final String? seniorName;

  @override
  ConsumerState<MedicationFormScreen> createState() => _MedicationFormScreenState();
}

class _MedicationFormScreenState extends ConsumerState<MedicationFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _dosageCtrl;
  late final TextEditingController _instructionsCtrl;
  late String _formIconKey;
  late String _frequencyType;
  late Set<int> _daysOfWeek;
  late int _intervalHours;
  late List<String> _timesOfDay;
  late DateTime _startDate;
  DateTime? _endDate;
  late int _graceMinutes;
  late int _snoozeMinutes;
  late bool _notifyCaregiversOnMissed;

  bool _saving = false;
  String? _validationError;
  MedicationModel? _conflictResult;
  late int _currentVersion;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final MedicationModel? m = widget.existing;
    _currentVersion = m?.version ?? 1;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _dosageCtrl = TextEditingController(text: m?.dosageNote ?? '');
    _instructionsCtrl = TextEditingController(text: m?.optionalNote ?? '');
    _formIconKey = m?.formIconKey ?? 'TABLET_ROUND';
    _frequencyType = m?.frequencyType ?? 'DAILY';
    _daysOfWeek = Set<int>.from(m?.daysOfWeek ?? const <int>[]);
    _intervalHours = m?.intervalHours ?? 8;
    _timesOfDay = List<String>.from(
      (m != null && m.timesOfDay.isNotEmpty) ? m.timesOfDay : const <String>['08:00'],
    );
    _startDate = _parseDate(m?.startDate) ?? DateTime.now();
    _endDate = _parseDate(m?.endDate);
    _graceMinutes = m?.graceMinutes ?? 60;
    _snoozeMinutes = m?.snoozeMinutes ?? 10;
    _notifyCaregiversOnMissed = m?.notifyCaregiversOnMissed ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }

  String _formatIsoDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  String _formatDisplayDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _addTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (picked == null) return;
    final String formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    if (!_timesOfDay.contains(formatted)) {
      setState(() {
        _timesOfDay.add(formatted);
        _timesOfDay.sort();
      });
    }
  }

  Future<void> _pickStartDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _pickEndDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate.add(const Duration(days: 30)),
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _endDate = picked);
    }
  }

  String? _validate(bool isAr) {
    if (_nameCtrl.text.trim().isEmpty) {
      return isAr
          ? 'اسم الدواء إجباري.'
          : 'Le nom du médicament est obligatoire.';
    }
    if (_timesOfDay.isEmpty) {
      return isAr
          ? 'أضف وقتاً واحداً على الأقل للتذكير.'
          : 'Ajoutez au moins un horaire de prise.';
    }
    if (_frequencyType == 'SPECIFIC_DAYS' && _daysOfWeek.isEmpty) {
      return isAr
          ? 'اختر يوماً واحداً على الأقل من الأسبوع.'
          : 'Sélectionnez au moins un jour de la semaine.';
    }
    if (_endDate != null) {
      final DateTime startDay = DateTime(_startDate.year, _startDate.month, _startDate.day);
      final DateTime endDay = DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
      if (endDay.isBefore(startDay)) {
        return isAr
            ? 'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية.'
            : 'La date de fin doit être postérieure à la date de début.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final String? err = _validate(isAr);
    if (err != null) {
      setState(() => _validationError = err);
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
      _conflictResult = null;
    });

    final AuthSessionState session = ref.read(authSessionStateProvider);
    final ScheduleRepository repo = ref.read(scheduleRepositoryProvider);
    final List<int> sortedDays = _daysOfWeek.toList()..sort();
    final MedicationUpsertInput input = MedicationUpsertInput(
      name: _nameCtrl.text.trim(),
      dosageNote: _dosageCtrl.text.trim(),
      optionalNote: _instructionsCtrl.text.trim(),
      formIconKey: _formIconKey,
      frequencyType: _frequencyType,
      daysOfWeek: _frequencyType == 'SPECIFIC_DAYS' ? sortedDays : const <int>[],
      intervalHours: _frequencyType == 'INTERVAL_HOURS' ? _intervalHours : null,
      timesOfDay: _timesOfDay,
      startDate: _formatIsoDate(_startDate),
      endDate: _endDate == null ? null : _formatIsoDate(_endDate!),
      graceMinutes: _graceMinutes,
      snoozeMinutes: _snoozeMinutes,
      notifyCaregiversOnMissed: _notifyCaregiversOnMissed,
    );

    try {
      final MedicationModel saved;
      if (_isEditing) {
        saved = await repo.updateMedication(
          session,
          widget.existing!.id,
          input,
          expectedVersion: _currentVersion,
        );
      } else {
        saved = await repo.createMedication(session, widget.seniorId, input);
      }
      if (!mounted) return;
      if (saved.conflictDetected) {
        setState(() {
          _saving = false;
          _conflictResult = saved;
          _currentVersion = saved.version;
        });
        return;
      }
      Navigator.of(context).pop<bool>(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _validationError = isAr
              ? 'تعذر الحفظ — تأكد من الصلاحيات أو الاتصال.'
              : "Impossible d'enregistrer (vérifiez la permission d'édition ou la connexion).";
        });
      }
    }
  }

  Future<void> _deleteMedication() async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool ok = await BinaryConfirmDialog.show(
      context,
      title: isAr ? 'أرشفة هذا الدواء؟' : 'Archiver ce médicament ?',
      message: isAr
          ? 'سيتم إيقاف التذكيرات المستقبلية لهذا الدواء مع الاحتفاظ بسجل المتابعة.'
          : 'Les rappels futurs seront arrêtés, tout en conservant l’historique de suivi.',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      await ref.read(scheduleRepositoryProvider).deleteMedication(session, widget.existing!.id);
      if (mounted) Navigator.of(context).pop<bool>(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _validationError = isAr
              ? 'تعذر الأرشفة — تحقق من الصلاحيات.'
              : "Impossible d'archiver ce médicament.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AmanPalette p = isDark ? AmanPalette.dark : AmanPalette.light;

    return PopScope<bool>(
      canPop: _conflictResult == null,
      onPopInvokedWithResult: (bool didPop, bool? _) {
        if (!didPop && _conflictResult != null) {
          Navigator.of(context).pop<bool>(true);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? (isAr ? 'تعديل الدواء' : 'Modifier le médicament')
              : (isAr ? 'إضافة دواء جديد' : 'Décrire un médicament'),
        ),
        actions: <Widget>[
          if (_isEditing)
            IconButton(
              key: const Key('med_form_delete_button'),
              tooltip: isAr ? 'أرشفة' : 'Archiver',
              onPressed: _saving ? null : _deleteMedication,
              icon: Icon(Icons.delete_outline_rounded, color: p.urgentSosRed),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
          if (widget.seniorName != null) ...<Widget>[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.brandPrimary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.volunteer_activism_rounded, color: p.brandPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'تخطيط لصالح : ${widget.seniorName}'
                          : 'Traitement planifié pour : ${widget.seniorName}',
                      style: TextStyle(color: p.brandPrimary, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_conflictResult != null) ...<Widget>[
            Card(
              color: p.warningAmber.withValues(alpha: 0.14),
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isAr
                          ? 'تم اكتشاف تعديل متزامن (LWW)'
                          : 'Modification concurrente détectée (LWW)',
                      style: TextStyle(color: p.warningAmber, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'تم حفظ النسخة الأحدث ويمكنك مراجعة سجل التعديلات.'
                          : 'La version la plus récente a été conservée. Vous pouvez consulter l’historique.',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              builder: (_) => SizedBox(
                                height: 320,
                                child: ConflictRevisionsDrawer(medicationId: _conflictResult!.id),
                              ),
                            );
                          },
                          icon: const Icon(Icons.history_rounded),
                          label: Text(isAr ? 'سجل التعديلات' : 'Voir l’historique'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pop<bool>(true),
                          child: Text(isAr ? 'حسناً' : 'Fermer'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          // Section 1: Medication identity & instructions
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isAr ? '1. وصف الدواء وإرشادات الاستعمال' : '1. Description du médicament',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('med_name_field'),
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'اسم الدواء *' : 'Nom du médicament *',
                      hintText: isAr ? 'مثال : سيمفاستاتين' : 'Ex : Simvastatine, Metformine...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('med_dosage_field'),
                    controller: _dosageCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'الجرعة والكمية' : 'Dosage & quantité',
                      hintText: isAr ? 'مثال : 5 ملغ — قرص واحد' : 'Ex : 5 mg — 1 comprimé',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('med_instructions_field'),
                    controller: _instructionsCtrl,
                    minLines: 3,
                    maxLines: 5,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'كيف ومتى يُستعمل الدواء؟ (ملاحظات للقريب)'
                          : 'Comment le prendre ? (instructions claires pour le senior)',
                      hintText: isAr
                          ? 'مثال : بعد العشاء مع كأس كبير من الماء...'
                          : 'Ex : Après le dîner avec un grand verre d’eau. Éviter le pamplemousse.',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Icon(Icons.lock_outline_rounded, size: 16, color: p.textSecondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'مشفر AES-256 — لا يُرسل اسم الدواء أبداً في الإشعارات.'
                              : 'Chiffré AES-256 (CNDP) — le nom du médicament n’apparaît jamais dans les alertes.',
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Section 2: Visual form picker
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isAr ? '2. الشكل البصري (يساعد على التعرّف السريع)' : '2. Forme visuelle (repère pour le senior)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _kMedFormOptions.map((_MedFormOption opt) {
                      final bool selected = _formIconKey == opt.key;
                      return InkWell(
                        key: Key('med_icon_${opt.key}'),
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => setState(() => _formIconKey = opt.key),
                        child: Container(
                          width: 104,
                          padding: const EdgeInsetsDirectional.all(10),
                          decoration: BoxDecoration(
                            color: selected ? p.brandPrimary.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected ? p.brandPrimary : p.borderSubtle,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              MedicationFormIcon(formIconKey: opt.key, size: 42),
                              const SizedBox(height: 6),
                              Text(
                                isAr ? opt.labelAr : opt.labelFr,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Section 3: Frequency & times
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isAr ? '3. التوقيت والتكرار (توقيت الدار البيضاء)' : '3. Fréquence & horaires (Casablanca)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        key: const Key('med_freq_DAILY'),
                        label: Text(isAr ? 'كل يوم' : 'Tous les jours'),
                        selected: _frequencyType == 'DAILY',
                        onSelected: (_) => setState(() => _frequencyType = 'DAILY'),
                      ),
                      ChoiceChip(
                        key: const Key('med_freq_SPECIFIC_DAYS'),
                        label: Text(isAr ? 'أيام محددة' : 'Jours précis'),
                        selected: _frequencyType == 'SPECIFIC_DAYS',
                        onSelected: (_) => setState(() => _frequencyType = 'SPECIFIC_DAYS'),
                      ),
                      ChoiceChip(
                        key: const Key('med_freq_INTERVAL_HOURS'),
                        label: Text(isAr ? 'كل بضع ساعات' : 'Par intervalle'),
                        selected: _frequencyType == 'INTERVAL_HOURS',
                        onSelected: (_) => setState(() => _frequencyType = 'INTERVAL_HOURS'),
                      ),
                    ],
                  ),
                  if (_frequencyType == 'SPECIFIC_DAYS') ...<Widget>[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _kWeekDays.map(((int, String, String) d) {
                        final bool active = _daysOfWeek.contains(d.$1);
                        return FilterChip(
                          key: Key('med_day_${d.$1}'),
                          label: Text(isAr ? d.$3 : d.$2),
                          selected: active,
                          onSelected: (bool v) {
                            setState(() {
                              if (v) {
                                _daysOfWeek.add(d.$1);
                              } else {
                                _daysOfWeek.remove(d.$1);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  if (_frequencyType == 'INTERVAL_HOURS') ...<Widget>[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: <int>[6, 8, 12].map((int h) {
                        return ChoiceChip(
                          label: Text(isAr ? 'كل $h ساعات' : 'Toutes les ${h}h'),
                          selected: _intervalHours == h,
                          onSelected: (_) => setState(() => _intervalHours = h),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    isAr ? 'ساعات التذكير :' : 'Horaires de prise :',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String t in _timesOfDay)
                        InputChip(
                          label: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          onDeleted: _timesOfDay.length <= 1
                              ? null
                              : () => setState(() => _timesOfDay.remove(t)),
                        ),
                      ActionChip(
                        key: const Key('med_add_time_button'),
                        avatar: const Icon(Icons.add_alarm_rounded, size: 18),
                        label: Text(isAr ? '+ إضافة وقت' : '+ Ajouter un horaire'),
                        onPressed: _addTime,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                          onPressed: _pickStartDate,
                          icon: const Icon(Icons.calendar_today_rounded, size: 18),
                          label: Text('${isAr ? 'البداية' : 'Début'} : ${_formatDisplayDate(_startDate)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                          onPressed: _pickEndDate,
                          icon: const Icon(Icons.event_rounded, size: 18),
                          label: Text(
                            _endDate == null
                                ? (isAr ? 'بدون تاريخ انتهاء' : 'Fin : en continu')
                                : '${isAr ? 'النهاية' : 'Fin'} : ${_formatDisplayDate(_endDate!)}',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_endDate != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => setState(() => _endDate = null),
                        child: Text(isAr ? 'إلغاء تاريخ الانتهاء' : 'Effacer la date de fin'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Section 4: Gentle alert & snooze settings
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isAr ? '4. إعدادات التذكير والتنبيه' : '4. Rappels & tranquillité',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isAr ? 'مهلة قبل إشعار النسيان :' : 'Délai avant alerte d’oubli :',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: <int>[30, 60, 90].map((int m) {
                      return ChoiceChip(
                        label: Text('$m min'),
                        selected: _graceMinutes == m,
                        onSelected: (_) => setState(() => _graceMinutes = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isAr ? 'مدة التأجيل المؤقت :' : 'Durée du report (max 2 fois) :',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: <int>[5, 10, 15].map((int m) {
                      return ChoiceChip(
                        label: Text('$m min'),
                        selected: _snoozeMinutes == m,
                        onSelected: (_) => setState(() => _snoozeMinutes = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isAr
                          ? 'إشعار الأقارب المصرح لهم عند نسيان الجرعة'
                          : 'Alerter les proches autorisés en cas d’oubli',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      isAr
                          ? 'إشعار عام بدون ذكر اسم الدواء'
                          : 'Alerte neutre sans jamais mentionner le nom du médicament',
                    ),
                    value: _notifyCaregiversOnMissed,
                    onChanged: (bool v) => setState(() => _notifyCaregiversOnMissed = v),
                  ),
                ],
              ),
            ),
          ),
          if (_validationError != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsetsDirectional.all(12),
              decoration: BoxDecoration(
                color: p.urgentSosRed.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.urgentSosRed),
              ),
              child: Text(
                _validationError!,
                style: TextStyle(color: p.urgentSosRed, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 18),
          ElevatedButton.icon(
            key: const Key('med_form_save_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: p.brandPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_rounded),
            label: Text(
              _isEditing
                  ? (isAr ? 'حفظ التعديلات' : 'Enregistrer les modifications')
                  : (isAr ? 'حفظ هذا الدواء' : 'Enregistrer ce médicament'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }
}
