package ma.emsi.amansenior.schedule.internal;

import net.javacrumbs.shedlock.spring.annotation.SchedulerLock;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
class MissedDoseSchedulerJob {

    private final ScheduleService scheduleService;

    MissedDoseSchedulerJob(ScheduleService scheduleService) {
        this.scheduleService = scheduleService;
    }

    @Scheduled(fixedDelay = 60_000L, initialDelay = 60_000L)
    @SchedulerLock(name = "schedule_missed_dose_tick", lockAtMostFor = "PT45S", lockAtLeastFor = "PT10S")
    void checkMissedDoses() {
        scheduleService.runMissedDoseEvaluationTick();
    }
}
