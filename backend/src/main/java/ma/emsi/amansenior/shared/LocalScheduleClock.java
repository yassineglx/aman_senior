package ma.emsi.amansenior.shared;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Resolves local wall-clock schedule slots per calendar day via IANA timezone rules
 * so Morocco's Africa/Casablanca Ramadan UTC+1 <-> UTC+0 shifts never drift doses or deadlines by 1 hour.
 */
public final class LocalScheduleClock {

    private LocalScheduleClock() {
    }

    public static Instant resolveDailySlot(LocalDate localDate, LocalTime localTime, ZoneId zoneId) {
        return ZonedDateTime.of(localDate, localTime, zoneId).toInstant();
    }

    public static List<Instant> expandDailyLocalTime(
            LocalDate startDate,
            int daysCount,
            LocalTime localTime,
            ZoneId zoneId
    ) {
        List<Instant> slots = new ArrayList<>(daysCount);
        for (int i = 0; i < daysCount; i++) {
            slots.add(resolveDailySlot(startDate.plusDays(i), localTime, zoneId));
        }
        return slots;
    }
}
