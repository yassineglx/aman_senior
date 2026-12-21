import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Resolves daily local wall-clock slots per calendar day in Morocco's IANA timezone
/// so Ramadan UTC+1 <-> UTC+0 shifts never cause a 1-hour alarm drift.
class CasablancaScheduleCalculator {
  CasablancaScheduleCalculator._();

  static bool _initialized = false;

  static void ensureInitialized() {
    if (!_initialized) {
      tz_data.initializeTimeZones();
      _initialized = true;
    }
  }

  static List<DateTime> expandDailyWallClockSlots({
    required DateTime startLocalDate,
    required int daysCount,
    required int hour,
    required int minute,
    String timeZoneName = 'Africa/Casablanca',
  }) {
    ensureInitialized();
    final tz.Location location = tz.getLocation(timeZoneName);
    final List<DateTime> slots = <DateTime>[];
    for (int i = 0; i < daysCount; i++) {
      final DateTime d = DateTime.utc(startLocalDate.year, startLocalDate.month, startLocalDate.day).add(Duration(days: i));
      final tz.TZDateTime local = tz.TZDateTime(location, d.year, d.month, d.day, hour, minute);
      slots.add(local.toUtc());
    }
    return slots;
  }

  static DateTime resolveLocalWallClockToUtc({
    required int year,
    required int month,
    required int day,
    required int hour,
    required int minute,
    String timeZoneName = 'Africa/Casablanca',
  }) {
    ensureInitialized();
    final tz.Location location = tz.getLocation(timeZoneName);
    return tz.TZDateTime(location, year, month, day, hour, minute).toUtc();
  }

  static tz.TZDateTime toLocalWallClock(DateTime utcInstant, {String timeZoneName = 'Africa/Casablanca'}) {
    ensureInitialized();
    return tz.TZDateTime.from(utcInstant.toUtc(), tz.getLocation(timeZoneName));
  }
}
