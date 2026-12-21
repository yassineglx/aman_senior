import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_overview_screen.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_repository.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_schedule_management_screen.dart';
import 'package:aman_senior/features/medications_doses/medication_form_screen.dart';
import 'package:aman_senior/features/medications_doses/schedule_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeScheduleRepository implements ScheduleRepository {
  MedicationUpsertInput? lastCreatedMed;
  MedicationUpsertInput? lastUpdatedMed;
  int? lastExpectedVersion;
  String? lastDeletedMedId;
  bool returnConflictOnUpdate = false;

  List<MedicationModel> meds = <MedicationModel>[
    const MedicationModel(
      id: 'med-1',
      name: 'Simvastatine',
      dosageNote: '5 mg — 1 comprimé',
      optionalNote: 'Après le dîner avec un grand verre d’eau',
      formIconKey: 'TABLET_ROUND',
      frequencyType: 'DAILY',
      timesOfDay: <String>['08:00', '20:00'],
      startDate: '2026-12-21',
      version: 2,
    ),
  ];

  List<AppointmentModel> appts = <AppointmentModel>[
    AppointmentModel(
      id: 'appt-1',
      scheduledAtUtc: DateTime.utc(2026, 12, 24, 9, 30),
      location: 'CHU Ibn Rochd',
      motif: 'Contrôle cardiologie annuel',
      status: 'PLANIFIE',
    ),
  ];

  @override
  Future<List<MedicationModel>> fetchMedications(AuthSessionState session, String seniorId) async => meds;

  @override
  Future<List<AppointmentModel>> fetchAppointments(AuthSessionState session, String seniorId) async => appts;

  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async {
    return ScheduleSnapshot(medications: meds, doses: const <DoseEventModel>[], appointments: appts);
  }

  @override
  Future<MedicationModel> createMedication(
    AuthSessionState session,
    String seniorId,
    MedicationUpsertInput input,
  ) async {
    lastCreatedMed = input;
    return MedicationModel(
      id: 'med-new',
      name: input.name.trim(),
      dosageNote: input.dosageNote,
      optionalNote: input.optionalNote,
      formIconKey: input.formIconKey,
      frequencyType: input.frequencyType,
      daysOfWeek: input.daysOfWeek,
      intervalHours: input.intervalHours,
      timesOfDay: input.timesOfDay,
      startDate: input.startDate,
      endDate: input.endDate,
      graceMinutes: input.graceMinutes,
      snoozeMinutes: input.snoozeMinutes,
      notifyCaregiversOnMissed: input.notifyCaregiversOnMissed,
    );
  }

  @override
  Future<MedicationModel> updateMedication(
    AuthSessionState session,
    String medicationId,
    MedicationUpsertInput input, {
    int? expectedVersion,
  }) async {
    lastUpdatedMed = input;
    lastExpectedVersion = expectedVersion;
    return MedicationModel(
      id: medicationId,
      name: input.name.trim(),
      dosageNote: input.dosageNote,
      optionalNote: input.optionalNote,
      formIconKey: input.formIconKey,
      frequencyType: input.frequencyType,
      daysOfWeek: input.daysOfWeek,
      timesOfDay: input.timesOfDay,
      version: (expectedVersion ?? 1) + 1,
      conflictDetected: returnConflictOnUpdate,
    );
  }

  @override
  Future<void> deleteMedication(AuthSessionState session, String medicationId) async {
    lastDeletedMedId = medicationId;
  }

  @override
  Future<AppointmentModel> createAppointment(
    AuthSessionState session,
    String seniorId,
    AppointmentUpsertInput input,
  ) async {
    return AppointmentModel(
      id: 'appt-new',
      scheduledAtUtc: input.scheduledAtUtc,
      location: input.location,
      motif: input.motif,
      status: 'PLANIFIE',
      remindOffsetsMinutes: input.remindOffsetsMinutes,
    );
  }

  @override
  Future<AppointmentModel> updateAppointment(
    AuthSessionState session,
    String appointmentId,
    AppointmentUpsertInput input, {
    int? expectedVersion,
  }) async {
    return AppointmentModel(
      id: appointmentId,
      scheduledAtUtc: input.scheduledAtUtc,
      location: input.location,
      motif: input.motif,
      status: input.status,
      remindOffsetsMinutes: input.remindOffsetsMinutes,
    );
  }

  @override
  Future<void> cancelAppointment(AuthSessionState session, String appointmentId) async {}

  @override
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose) async => dose;

  @override
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose) async => dose;
}

class _FakeCaregiverRepo extends CaregiverRepository {
  _FakeCaregiverRepo() : super(SessionAndApiEngine());

  @override
  Future<List<LinkedSeniorSummary>> listLinkedSeniors(AuthSessionState session) async {
    return const <LinkedSeniorSummary>[
      LinkedSeniorSummary(seniorId: 's-1', seniorName: 'Hajj Ahmed Bennani'),
    ];
  }

  @override
  Future<CaregiverSeniorOverview> fetchOverview(AuthSessionState session, String seniorId) async {
    return const CaregiverSeniorOverview(
      seniorId: 's-1',
      seniorName: 'Hajj Ahmed Bennani',
      grantedPermissions: CarePermissionsView(
        canViewCheckins: true,
        canViewMedications: true,
        canViewAppointments: true,
        canEditReminders: true,
        receivesAbsenceAlerts: true,
        receivesMissedDoseAlerts: true,
        receivesHelpRequests: true,
      ),
      todayDosesSummary: <String, dynamic>{'taken': 1, 'total': 2},
      upcomingMedications: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'med-1',
          'name': 'Simvastatine',
          'dosageNote': '5 mg',
          'optionalNote': 'Après le dîner avec un verre d’eau',
          'formIconKey': 'TABLET_ROUND',
        },
      ],
      upcomingAppointments: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'appt-1',
          'motif': 'Contrôle cardiologie annuel',
          'location': 'CHU Ibn Rochd',
          'scheduledAt': '2026-12-24T09:30:00Z',
        },
      ],
    );
  }
}

void main() {
  const AuthSessionState caregiverSession = AuthSessionState(
    isAuthenticated: true,
    userId: 'cg-1',
    fullName: 'Youssef Bennani',
    role: AppUserRole.proche,
    accessToken: 'tok-cg',
  );

  testWidgets('MedicationFormScreen validates inputs and submits full description, visual form & days', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _FakeScheduleRepository fakeSchedule = _FakeScheduleRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => caregiverSession),
          scheduleRepositoryProvider.overrideWithValue(fakeSchedule),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const MedicationFormScreen(seniorId: 's-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty name must block submit and show validation feedback
    await tester.ensureVisible(find.byKey(const Key('med_form_save_button')));
    await tester.tap(find.byKey(const Key('med_form_save_button')));
    await tester.pumpAndSettle();
    expect(fakeSchedule.lastCreatedMed, isNull);
    expect(find.textContaining('obligatoire'), findsOneWidget);

    // Fill rich medication description, visual form INHALER, SPECIFIC_DAYS (Lun/Mer)
    await tester.enterText(find.byKey(const Key('med_name_field')), 'Salbutamol');
    await tester.enterText(find.byKey(const Key('med_dosage_field')), '2 bouffées');
    await tester.enterText(
      find.byKey(const Key('med_instructions_field')),
      'Bien agiter et rincer la bouche après inhalation',
    );
    await tester.ensureVisible(find.byKey(const Key('med_icon_INHALER')));
    await tester.tap(find.byKey(const Key('med_icon_INHALER')));
    await tester.ensureVisible(find.byKey(const Key('med_freq_SPECIFIC_DAYS')));
    await tester.tap(find.byKey(const Key('med_freq_SPECIFIC_DAYS')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('med_day_1')));
    await tester.tap(find.byKey(const Key('med_day_1')));
    await tester.tap(find.byKey(const Key('med_day_3')));

    await tester.ensureVisible(find.byKey(const Key('med_form_save_button')));
    await tester.tap(find.byKey(const Key('med_form_save_button')));
    await tester.pumpAndSettle();

    expect(fakeSchedule.lastCreatedMed, isNotNull);
    expect(fakeSchedule.lastCreatedMed!.name, equals('Salbutamol'));
    expect(fakeSchedule.lastCreatedMed!.dosageNote, equals('2 bouffées'));
    expect(
      fakeSchedule.lastCreatedMed!.optionalNote,
      equals('Bien agiter et rincer la bouche après inhalation'),
    );
    expect(fakeSchedule.lastCreatedMed!.formIconKey, equals('INHALER'));
    expect(fakeSchedule.lastCreatedMed!.frequencyType, equals('SPECIFIC_DAYS'));
    expect(fakeSchedule.lastCreatedMed!.daysOfWeek, containsAll(<int>[1, 3]));
  });

  testWidgets('CaregiverScheduleManagementScreen enforces read-only mode when canEditReminders is false', (WidgetTester tester) async {
    final _FakeScheduleRepository fakeSchedule = _FakeScheduleRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => caregiverSession),
          scheduleRepositoryProvider.overrideWithValue(fakeSchedule),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const CaregiverScheduleManagementScreen(
            seniorId: 's-1',
            seniorName: 'Lalla Fatima',
            canEditReminders: false,
            canViewMedications: true,
            canViewAppointments: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Simvastatine'), findsOneWidget);
    expect(find.textContaining('Après le dîner'), findsOneWidget);
    expect(find.byKey(const Key('caregiver_edit_locked_banner')), findsOneWidget);
    expect(find.byKey(const Key('caregiver_add_med_fab')), findsNothing);
  });

  testWidgets('CaregiverOverviewScreen renders appointment motif (not generic title) and medication instructions', (WidgetTester tester) async {
    final _FakeCaregiverRepo fakeRepo = _FakeCaregiverRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => caregiverSession),
          caregiverRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const Scaffold(body: CaregiverOverviewScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Contrôle cardiologie annuel'), findsOneWidget);
    expect(find.textContaining('Après le dîner'), findsOneWidget);
    expect(find.byKey(const Key('caregiver_manage_schedule_button')), findsOneWidget);
  });

  testWidgets('MedicationFormScreen LWW conflict updates expectedVersion on retry and blocks SPECIFIC_DAYS with 0 days', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _FakeScheduleRepository fakeSchedule = _FakeScheduleRepository()
      ..returnConflictOnUpdate = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => caregiverSession),
          scheduleRepositoryProvider.overrideWithValue(fakeSchedule),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: MedicationFormScreen(
            seniorId: 's-1',
            existing: fakeSchedule.meds.first,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Selecting SPECIFIC_DAYS with 0 days selected must block save
    await tester.ensureVisible(find.byKey(const Key('med_freq_SPECIFIC_DAYS')));
    await tester.tap(find.byKey(const Key('med_freq_SPECIFIC_DAYS')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('med_form_save_button')));
    await tester.tap(find.byKey(const Key('med_form_save_button')));
    await tester.pumpAndSettle();
    expect(fakeSchedule.lastUpdatedMed, isNull);

    // Switch back to DAILY -> first save triggers LWW conflict (expectedVersion=2 -> returns version=3)
    await tester.ensureVisible(find.byKey(const Key('med_freq_DAILY')));
    await tester.tap(find.byKey(const Key('med_freq_DAILY')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('med_form_save_button')));
    await tester.tap(find.byKey(const Key('med_form_save_button')));
    await tester.pumpAndSettle();
    expect(fakeSchedule.lastExpectedVersion, equals(2));
    expect(find.textContaining('Modification concurrente'), findsOneWidget);

    // Retrying save MUST send the new server version (3), not stale 2!
    fakeSchedule.returnConflictOnUpdate = false;
    await tester.ensureVisible(find.byKey(const Key('med_form_save_button')));
    await tester.tap(find.byKey(const Key('med_form_save_button')));
    await tester.pumpAndSettle();
    expect(fakeSchedule.lastExpectedVersion, equals(3));
  });
}
