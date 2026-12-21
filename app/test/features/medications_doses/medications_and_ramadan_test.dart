import 'package:aman_senior/core/alarms/casablanca_schedule_calculator.dart';
import 'package:aman_senior/design_system/medication_form_icon.dart';
import 'package:aman_senior/features/medications_doses/schedule_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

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
}
