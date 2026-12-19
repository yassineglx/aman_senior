import 'package:aman_senior/core/alarms/local_alarm_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('caps high-frequency weekly schedules (126 doses + 7 checkins) to <= 64 iOS OS slots', () {
    final DateTime now = DateTime.utc(2027, 2, 10, 7, 0);
    final List<LocalReminderSlot> candidates = <LocalReminderSlot>[
      for (int i = 0; i < 126; i++)
        LocalReminderSlot(
          slotId: 'dose-$i',
          scheduledAtUtc: now.add(Duration(hours: i * 1)),
          kind: LocalReminderKind.medicationOrAppointment,
          title: 'Medication Reminder',
        ),
      for (int d = 0; d < 7; d++)
        LocalReminderSlot(
          slotId: 'checkin-$d',
          scheduledAtUtc: now.add(Duration(days: d, hours: 4)),
          kind: LocalReminderKind.dailyCheckinDeadline,
          title: 'Je vais bien ?',
        ),
    ];

    final List<LocalReminderSlot> scheduled = RollingAlarmPlanner.capForIosRollingWindow(
      candidates,
      nowUtc: now,
    );

    expect(scheduled.length, equals(64));
    expect(
      scheduled.where((LocalReminderSlot s) => s.kind == LocalReminderKind.dailyCheckinDeadline).length,
      equals(4),
    );
    expect(
      scheduled.where((LocalReminderSlot s) => s.kind == LocalReminderKind.medicationOrAppointment).length,
      equals(60),
    );
  });
}
