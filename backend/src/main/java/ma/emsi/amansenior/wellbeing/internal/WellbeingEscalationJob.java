package ma.emsi.amansenior.wellbeing.internal;

import net.javacrumbs.shedlock.spring.annotation.SchedulerLock;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
class WellbeingEscalationJob {

    private final WellbeingService wellbeingService;

    WellbeingEscalationJob(WellbeingService wellbeingService) {
        this.wellbeingService = wellbeingService;
    }

    @Scheduled(fixedDelay = 60_000L, initialDelay = 60_000L)
    @SchedulerLock(name = "wellbeing_absence_escalation_tick", lockAtMostFor = "PT45S", lockAtLeastFor = "PT10S")
    void evaluateAbsenceEscalations() {
        wellbeingService.runEscalationEvaluationTick();
    }
}
