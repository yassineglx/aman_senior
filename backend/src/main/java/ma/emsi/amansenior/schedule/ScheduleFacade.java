package ma.emsi.amansenior.schedule;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public interface ScheduleFacade {
    Map<String, Object> exportSeniorScheduleData(UUID seniorId);

    TodayDosesSummaryDto getTodayDosesSummary(UUID seniorId, LocalDate localDate);

    List<Map<String, Object>> listActiveMedicationsSummary(UUID seniorId);

    List<Map<String, Object>> listUpcomingAppointmentsSummary(UUID seniorId);

    int materializeWindow(UUID medicationId, LocalDate startDate, int daysCount);

    int runMissedDoseEvaluationTick();

    AdherenceStatsDto computeAdherenceStats(UUID seniorId, int days);

    record TodayDosesSummaryDto(int taken, int missed, int pending, int total, int adherencePercent) {
    }

    record AdherenceStatsDto(
            int days,
            int takenCount,
            int missedCount,
            int pendingCount,
            int adherenceRatePercent,
            List<Map<String, Object>> dailyBreakdown
    ) {
    }
}
