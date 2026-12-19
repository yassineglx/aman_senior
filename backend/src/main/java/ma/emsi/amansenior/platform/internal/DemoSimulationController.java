package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.schedule.ScheduleFacade;
import ma.emsi.amansenior.shared.MutableTimeProvider;
import ma.emsi.amansenior.wellbeing.WellbeingFacade;
import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;

@RestController
@Profile({"dev", "demo", "local"})
@RequestMapping("/api/v1/dev")
class DemoSimulationController {

    private final MutableTimeProvider timeProvider;
    private final ScheduleFacade scheduleFacade;
    private final WellbeingFacade wellbeingFacade;
    private final OutboundFallbackRepository fallbackRepository;

    DemoSimulationController(
            MutableTimeProvider timeProvider,
            ScheduleFacade scheduleFacade,
            WellbeingFacade wellbeingFacade,
            OutboundFallbackRepository fallbackRepository
    ) {
        this.timeProvider = timeProvider;
        this.scheduleFacade = scheduleFacade;
        this.wellbeingFacade = wellbeingFacade;
        this.fallbackRepository = fallbackRepository;
    }

    record AdvanceClockRequest(long minutes) {}

    @PostMapping("/clock/advance")
    Map<String, Object> advanceClock(@RequestBody AdvanceClockRequest req) {
        Instant now = timeProvider.advanceBy(Duration.ofMinutes(req.minutes()));
        int missedDoses = scheduleFacade.runMissedDoseEvaluationTick();
        wellbeingFacade.runEscalationEvaluationTick();
        return Map.of(
                "virtualNowUtc", now.toString(),
                "advancedMinutes", req.minutes(),
                "missedDosesTransitioned", missedDoses
        );
    }

    @PostMapping("/clock/reset")
    Map<String, Object> resetClock() {
        timeProvider.reset();
        return Map.of("virtualNowUtc", timeProvider.now().toString(), "reset", true);
    }

    @GetMapping("/outbound-messages")
    List<Map<String, Object>> listOutboundFallbacks() {
        return fallbackRepository.findTop50ByOrderByCreatedAtDesc().stream()
                .map(m -> Map.<String, Object>of(
                        "id", m.getId(),
                        "channel", m.getChannel(),
                        "destination", m.getDestination(),
                        "safeBody", m.getSafeBody(),
                        "providerStatus", m.getProviderStatus(),
                        "createdAt", m.getCreatedAt().toString()
                )).toList();
    }
}
