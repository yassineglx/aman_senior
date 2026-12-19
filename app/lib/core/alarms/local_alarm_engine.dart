import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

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

/// Deep Engine 3: LocalAlarmEngine enforcing iOS 64-notification cap (max 60 schedule + 4 check-in slots)
/// and scheduling real local alarms on Android/iOS via flutter_local_notifications (Africa/Casablanca Ramadan-safe).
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
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  List<LocalReminderSlot> _scheduled = const <LocalReminderSlot>[];
  bool _initialized = false;

  List<LocalReminderSlot> get currentScheduled => _scheduled;

  Future<void> _ensureInitialized() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    try {
      tz_data.initializeTimeZones();
      const InitializationSettings settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestSoundPermission: true,
          requestBadgePermission: true,
        ),
      );
      await _plugin.initialize(settings);
      final AndroidFlutterLocalNotificationsPlugin? android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      await android?.requestExactAlarmsPermission();
    } catch (_) {
      // Safe fallback in unit tests or unsupported desktop platforms.
    }
  }

  @override
  Future<List<LocalReminderSlot>> reconcileRollingSchedule(
    List<LocalReminderSlot> next7Days, {
    DateTime? nowUtc,
  }) async {
    final DateTime reference = nowUtc ?? DateTime.now().toUtc();
    _scheduled = RollingAlarmPlanner.capForIosRollingWindow(
      next7Days,
      nowUtc: reference,
    );

    if (kIsWeb) return _scheduled;

    try {
      await _ensureInitialized();
      await _plugin.cancelAll();
      final tz.Location casablanca = tz.getLocation('Africa/Casablanca');

      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          'aman_senior_reminders',
          'Rappels Aman Senior',
          channelDescription: 'Rappels de médicaments, rendez-vous et confirmation quotidienne',
          importance: Importance.max,
          priority: Priority.high,
          actions: <AndroidNotificationAction>[
            AndroidNotificationAction('MARK_TAKEN', 'Pris', showsUserInterface: true),
            AndroidNotificationAction('SNOOZE_10M', 'Reporter 10 min', showsUserInterface: true),
          ],
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBadge: true),
      );

      for (int i = 0; i < _scheduled.length; i += 1) {
        final LocalReminderSlot slot = _scheduled[i];
        final tz.TZDateTime target = tz.TZDateTime.from(slot.scheduledAtUtc, casablanca);
        await _plugin.zonedSchedule(
          i + 1,
          slot.kind == LocalReminderKind.dailyCheckinDeadline
              ? 'Confirmation quotidienne'
              : 'Rappel programmé',
          slot.title,
          target,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {
      // Safe fallback in tests or devices without notification channels.
    }
    return _scheduled;
  }
}

final Provider<LocalAlarmEngine> localAlarmEngineProvider = Provider<LocalAlarmEngine>(
  (Ref ref) => DefaultLocalAlarmEngine(),
);
