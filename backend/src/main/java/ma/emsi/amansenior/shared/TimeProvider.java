package ma.emsi.amansenior.shared;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;

public interface TimeProvider {
    Instant now();

    default LocalDate todayIn(ZoneId zoneId) {
        return now().atZone(zoneId).toLocalDate();
    }
}
