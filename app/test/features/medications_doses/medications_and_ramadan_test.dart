import 'package:aman_senior/core/alarms/casablanca_schedule_calculator.dart';
import 'package:aman_senior/design_system/medication_form_icon.dart';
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
}
