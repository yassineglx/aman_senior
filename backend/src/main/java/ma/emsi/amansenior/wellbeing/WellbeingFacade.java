package ma.emsi.amansenior.wellbeing;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public interface WellbeingFacade {
    TodayCheckinStatusDto getTodayStatus(UUID seniorId);

    List<Map<String, Object>> listOpenAbsenceAlertsForSenior(UUID seniorId);

    Map<String, Object> getPauseStatus(UUID seniorId);

    void runEscalationEvaluationTick();

    CheckinStatsDto computeCheckinStats(UUID seniorId, int days);

    int purgeCheckinsOlderThan(LocalDate cutoffDate);

    record TodayCheckinStatusDto(
            boolean confirmedToday,
            LocalDate localDate,
            Instant confirmedAtUtc,
            String mood,
            String source
    ) {
    }

    record CheckinStatsDto(
            int days,
            int confirmedDays,
            int totalActiveDays,
            int regularityRatePercent,
            Map<String, Long> moodDistribution,
            List<Map<String, Object>> dailyBreakdown
    ) {
    }
}
