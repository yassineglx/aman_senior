package ma.emsi.amansenior.shared;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class RamadanClockTransitionTest {

    private static final ZoneId CASABLANCA = ZoneId.of("Africa/Casablanca");

    @Test
    void preservesExactLocalWallClockHourAcrossMorocco2027RamadanTransitions() {
        // Around Feb–Mar 2027 Morocco shifts UTC+1 -> UTC+0 for Ramadan and back to UTC+1 after Ramadan.
        // Expanding a 45-day window starting 2027-02-01 for an 08:00 daily medication MUST stay 08:00 local every single day!
        LocalDate start = LocalDate.of(2027, 2, 1);
        LocalTime morningDose = LocalTime.of(8, 0);

        List<Instant> instants = LocalScheduleClock.expandDailyLocalTime(start, 45, morningDose, CASABLANCA);

        assertThat(instants).hasSize(45);
        for (int i = 0; i < instants.size(); i++) {
            ZonedDateTime local = instants.get(i).atZone(CASABLANCA);
            assertThat(local.toLocalDate()).isEqualTo(start.plusDays(i));
            assertThat(local.toLocalTime()).isEqualTo(morningDose);
        }

        // Also verify spring-forward gap resilience (e.g. 02:30 local when clocks jump 02:00 -> 03:00 never throws!)
        List<Instant> gapSafe = LocalScheduleClock.expandDailyLocalTime(
                LocalDate.of(2027, 3, 1), 25, LocalTime.of(2, 30), CASABLANCA
        );
        assertThat(gapSafe).hasSize(25);
    }
}
