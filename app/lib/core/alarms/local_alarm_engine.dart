import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LocalReminderKind { medicationOrAppointment, dailyCheckinDeadline }

class LocalReminderSlot {
  const LocalReminderSlot({
    required this.slotId,
    required this.scheduledAtUtc,
    required this.kind,
    required this.title,
  });

  final String slotId;
  final DateTime scheduledAtUtc;
  final LocalReminderKind kind;
  final String title;
}

/// Deep Engine 3: LocalAlarmEngine enforcing iOS 64-notification cap (max 60 schedule + 4 check-in slots).
class RollingAlarmPlanner {
  const RollingAlarmPlanner._();

  static const int maxScheduleSlots = 60;
  static const int maxCheckinSlots = 4;
  static const int hardIosNotificationLimit = 64;

  static List<LocalReminderSlot> capForIosRollingWindow(
    List<LocalReminderSlot> candidates, {
    required DateTime nowUtc,
  }) {
    final List<LocalReminderSlot> future = candidates
        .where((LocalReminderSlot s) => !s.scheduledAtUtc.isBefore(nowUtc))
        .toList()
      ..sort((LocalReminderSlot a, LocalReminderSlot b) => a.scheduledAtUtc.compareTo(b.scheduledAtUtc));

    final List<LocalReminderSlot> scheduleSlots = future
        .where((LocalReminderSlot s) => s.kind == LocalReminderKind.medicationOrAppointment)
        .take(maxScheduleSlots)
        .toList();

    final List<LocalReminderSlot> checkinSlots = future
        .where((LocalReminderSlot s) => s.kind == LocalReminderKind.dailyCheckinDeadline)
        .take(maxCheckinSlots)
        .toList();

    final List<LocalReminderSlot> combined = <LocalReminderSlot>[...scheduleSlots, ...checkinSlots]
      ..sort((LocalReminderSlot a, LocalReminderSlot b) => a.scheduledAtUtc.compareTo(b.scheduledAtUtc));

    return combined.take(hardIosNotificationLimit).toList();
  }
}

abstract interface class LocalAlarmEngine {
  Future<List<LocalReminderSlot>> reconcileRollingSchedule(
    List<LocalReminderSlot> next7Days, {
    DateTime? nowUtc,
  });
}

class DefaultLocalAlarmEngine implements LocalAlarmEngine {
  List<LocalReminderSlot> _scheduled = const <LocalReminderSlot>[];

  List<LocalReminderSlot> get currentScheduled => _scheduled;

  @override
  Future<List<LocalReminderSlot>> reconcileRollingSchedule(
    List<LocalReminderSlot> next7Days, {
    DateTime? nowUtc,
  }) async {
    _scheduled = RollingAlarmPlanner.capForIosRollingWindow(
      next7Days,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
    return _scheduled;
  }
}

final Provider<LocalAlarmEngine> localAlarmEngineProvider = Provider<LocalAlarmEngine>(
  (Ref ref) => DefaultLocalAlarmEngine(),
);
