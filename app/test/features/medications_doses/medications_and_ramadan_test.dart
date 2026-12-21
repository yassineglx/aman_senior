import 'package:aman_senior/core/alarms/casablanca_schedule_calculator.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/design_system/medication_form_icon.dart';
import 'package:aman_senior/features/medications_doses/next_medication_slot.dart';
import 'package:aman_senior/features/medications_doses/schedule_repository.dart';
import 'package:aman_senior/features/medications_doses/senior_medications_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

class _StubScheduleRepo implements ScheduleRepository {
  _StubScheduleRepo({this.meds = const <MedicationModel>[]});
  final List<MedicationModel> meds;

  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async =>
      ScheduleSnapshot(medications: meds, doses: const <DoseEventModel>[], appointments: const <AppointmentModel>[]);
  @override
  Future<List<MedicationModel>> fetchMedications(AuthSessionState session, String seniorId) async => meds;
  @override
  Future<List<AppointmentModel>> fetchAppointments(AuthSessionState session, String seniorId) async => const <AppointmentModel>[];
  @override
  Future<MedicationModel> createMedication(AuthSessionState session, String seniorId, MedicationUpsertInput input) async => meds.first;
  @override
  Future<MedicationModel> updateMedication(AuthSessionState session, String medicationId, MedicationUpsertInput input, {int? expectedVersion}) async => meds.first;
  @override
  Future<void> deleteMedication(AuthSessionState session, String medicationId) async {}
  @override
  Future<AppointmentModel> createAppointment(AuthSessionState session, String seniorId, AppointmentUpsertInput input) async => throw UnimplementedError();
  @override
  Future<AppointmentModel> updateAppointment(AuthSessionState session, String appointmentId, AppointmentUpsertInput input, {int? expectedVersion}) async => throw UnimplementedError();
  @override
  Future<void> cancelAppointment(AuthSessionState session, String appointmentId) async {}
  @override
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose) async => dose;
  @override
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose) async => dose;
}

void main() {
  test('CasablancaScheduleCalculator keeps exact 08:00 wall-clock hour across 2027 Ramadan UTC+1 <-> UTC+0 shifts', () {
    final List<DateTime> slots = CasablancaScheduleCalculator.expandDailyWallClockSlots(
      startLocalDate: DateTime(2027, 2, 1),
      daysCount: 45,
      hour: 8,
      minute: 0,
    );

    expect(slots.length, equals(45));
    for (final DateTime utc in slots) {
      final tz.TZDateTime local = CasablancaScheduleCalculator.toLocalWallClock(utc);
      expect(local.hour, equals(8));
      expect(local.minute, equals(0));
    }
  });

  testWidgets('MedicationFormIcon renders emerald checkmark badge when taken', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MedicationFormIcon(formIconKey: 'INHALER', taken: true),
        ),
      ),
    );
    expect(find.byIcon(Icons.air_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  test('MedicationModel & MedicationUpsertInput preserve instructions, frequency, dates, and normalize Arabic times', () {
    final MedicationModel parsed = MedicationModel.fromJson(<String, dynamic>{
      'id': 'med-1',
      'name': 'Simvastatine',
      'dosageNote': '5 mg — 1 comprimé',
      'optionalNote': 'Après le dîner avec un grand verre d’eau',
      'formIconKey': 'INHALER',
      'frequencyType': 'SPECIFIC_DAYS',
      'daysOfWeek': <int>[1, 3, 5],
      'timesOfDay': <String>['08:00', '20:00'],
      'startDate': '2026-12-21',
      'endDate': '2027-01-21',
      'graceMinutes': 45,
      'snoozeMinutes': 15,
      'notifyCaregiversOnMissed': true,
      'lastModifiedByCaregiver': true,
      'version': 3,
      'conflictDetected': true,
    });
    expect(parsed.optionalNote, equals('Après le dîner avec un grand verre d’eau'));
    expect(parsed.frequencyType, equals('SPECIFIC_DAYS'));
    expect(parsed.daysOfWeek, equals(<int>[1, 3, 5]));
    expect(parsed.startDate, equals('2026-12-21'));
    expect(parsed.endDate, equals('2027-01-21'));
    expect(parsed.graceMinutes, equals(45));
    expect(parsed.snoozeMinutes, equals(15));
    expect(parsed.notifyCaregiversOnMissed, isTrue);
    expect(parsed.version, equals(3));
    expect(parsed.conflictDetected, isTrue);

    const MedicationUpsertInput input = MedicationUpsertInput(
      name: '  Metformine  ',
      dosageNote: '500 mg',
      optionalNote: 'Au milieu du repas',
      formIconKey: 'TABLET_ROUND',
      frequencyType: 'SPECIFIC_DAYS',
      daysOfWeek: <int>[1, 3, 5],
      timesOfDay: <String>['٠٨:٠٠', '٢٠:٣٠'],
      startDate: '2026-12-21',
      endDate: '2027-03-01',
      graceMinutes: 60,
      snoozeMinutes: 10,
      notifyCaregiversOnMissed: false,
    );
    final Map<String, Object?> createJson = input.toCreateJson();
    expect(createJson['name'], equals('Metformine'));
    expect(createJson['optionalNote'], equals('Au milieu du repas'));
    expect(createJson['timesOfDay'], equals(<String>['08:00', '20:30']));
    expect(createJson['notifyCaregiversOnMissed'], isFalse);

    final Map<String, Object?> updateJson = input.toUpdateJson(expectedVersion: 3);
    expect(updateJson['expectedVersion'], equals(3));
    expect(updateJson['clientUpdatedAt'], isA<String>());

    final AppointmentUpsertInput apptInput = AppointmentUpsertInput(
      scheduledAtUtc: DateTime.utc(2027, 1, 10, 9, 30),
      motif: 'Cardiologie',
      location: 'CHU Ibn Rochd',
      remindOffsetsMinutes: const <int>[1440, 120],
      status: 'PLANIFIE',
    );
    expect(apptInput.toCreateJson()['motif'], equals('Cardiologie'));
    expect(apptInput.toUpdateJson(expectedVersion: 2)['expectedVersion'], equals(2));
  });

  testWidgets('NextMedicationSlotCard renders honest empty state (zero hardcoded Simvastatine)', (WidgetTester tester) async {
    const AuthSessionState senior = AuthSessionState(
      isAuthenticated: true,
      userId: 's-empty',
      fullName: 'Nouveau Senior',
      role: AppUserRole.senior,
      accessToken: 'tok',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => senior),
          scheduleRepositoryProvider.overrideWithValue(_StubScheduleRepo()),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const Scaffold(body: NextMedicationSlotCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Simvastatine'), findsNothing);
    expect(find.textContaining('Aucun médicament'), findsOneWidget);
  });

  testWidgets('SeniorMedicationsListScreen opens medication detail sheet with caregiver instructions and TTS button', (WidgetTester tester) async {
    const AuthSessionState senior = AuthSessionState(
      isAuthenticated: true,
      userId: 's-1',
      fullName: 'Hajj Ahmed',
      role: AppUserRole.senior,
      accessToken: 'tok',
    );
    final _StubScheduleRepo repo = _StubScheduleRepo(
      meds: const <MedicationModel>[
        MedicationModel(
          id: 'm-1',
          name: 'Metformine',
          dosageNote: '500 mg',
          optionalNote: 'Prendre au milieu du repas avec un grand verre d’eau.',
          formIconKey: 'CAPSULE',
          timesOfDay: <String>['08:00', '20:00'],
          startDate: '2026-12-21',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => senior),
          scheduleRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const SeniorMedicationsListScreen(seniorId: 's-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Metformine'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Prendre au milieu du repas'), findsAtLeastNWidgets(1));
    expect(find.text('Instructions d’utilisation :'), findsOneWidget);
    expect(find.byKey(const Key('med_detail_listen_button')), findsOneWidget);
  });

  testWidgets('NextMedicationSlotCard ignores past MANQUEE doses and archived-med doses', (WidgetTester tester) async {
    const AuthSessionState senior = AuthSessionState(
      isAuthenticated: true,
      userId: 's-1',
      fullName: 'Hajj Ahmed',
      role: AppUserRole.senior,
      accessToken: 'tok',
    );
    final _StubScheduleRepoWithDoses repo = _StubScheduleRepoWithDoses(
      meds: const <MedicationModel>[
        MedicationModel(
          id: 'm-active',
          name: 'Amlodipine',
          formIconKey: 'TABLET_ROUND',
          timesOfDay: <String>['20:00'],
        ),
      ],
      doses: <DoseEventModel>[
        DoseEventModel(
          id: 'd-archived',
          medicationId: 'm-deleted-old',
          scheduledAtUtc: DateTime.utc(2026, 12, 18, 8, 0),
          status: 'PRISE',
        ),
        DoseEventModel(
          id: 'd-missed',
          medicationId: 'm-active',
          scheduledAtUtc: DateTime.utc(2026, 12, 19, 8, 0),
          status: 'MANQUEE',
        ),
        DoseEventModel(
          id: 'd-upcoming',
          medicationId: 'm-active',
          scheduledAtUtc: DateTime.utc(2026, 12, 21, 19, 0),
          status: 'PLANIFIEE',
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => senior),
          scheduleRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const Scaffold(body: NextMedicationSlotCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Amlodipine • 20:00'), findsOneWidget);
  });
}

class _StubScheduleRepoWithDoses extends _StubScheduleRepo {
  _StubScheduleRepoWithDoses({super.meds, required this.doses});
  final List<DoseEventModel> doses;
  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async =>
      ScheduleSnapshot(medications: meds, doses: doses, appointments: const <AppointmentModel>[]);
}
