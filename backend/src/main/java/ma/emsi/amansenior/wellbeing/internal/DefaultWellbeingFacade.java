package ma.emsi.amansenior.wellbeing.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.shared.TimeProvider;
import ma.emsi.amansenior.wellbeing.WellbeingFacade;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
class DefaultWellbeingFacade implements WellbeingFacade {

    private final WellbeingService wellbeingService;
    private final DailyCheckinRepository checkinRepository;
    private final AlertCaseRepository alertCaseRepository;
    private final IdentityFacade identityFacade;
    private final TimeProvider timeProvider;

    DefaultWellbeingFacade(
            WellbeingService wellbeingService,
            DailyCheckinRepository checkinRepository,
            AlertCaseRepository alertCaseRepository,
            IdentityFacade identityFacade,
            TimeProvider timeProvider
    ) {
        this.wellbeingService = wellbeingService;
        this.checkinRepository = checkinRepository;
        this.alertCaseRepository = alertCaseRepository;
        this.identityFacade = identityFacade;
        this.timeProvider = timeProvider;
    }

    @Override
    @Transactional(readOnly = true)
    public TodayCheckinStatusDto getTodayStatus(UUID seniorId) {
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate today = timeProvider.todayIn(zoneId);
        return checkinRepository.findBySeniorIdAndLocalDate(seniorId, today)
                .map(c -> new TodayCheckinStatusDto(true, c.getLocalDate(), c.getConfirmedAt(), c.getMood(), c.getSource()))
                .orElseGet(() -> new TodayCheckinStatusDto(false, today, null, null, null));
    }

    @Override
    @Transactional(readOnly = true)
    public List<Map<String, Object>> listOpenAbsenceAlertsForSenior(UUID seniorId) {
        return alertCaseRepository.findBySeniorIdAndStatusIn(seniorId, List.of("OPEN", "ACKNOWLEDGED")).stream()
                .map(a -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", a.getId());
                    m.put("alertType", a.getAlertType());
                    m.put("localDate", a.getLocalDate().toString());
                    m.put("status", a.getStatus());
                    m.put("currentEscalationLevel", a.getCurrentEscalationLevel());
                    m.put("acknowledgedBy", a.getAcknowledgedBy());
                    return m;
                }).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public Map<String, Object> getPauseStatus(UUID seniorId) {
        WellbeingSettingsEntity s = wellbeingService.loadOrDefaultSettings(seniorId);
        Instant now = timeProvider.now();
        boolean paused = s.getPauseEnd() != null && s.getPauseEnd().isAfter(now)
                && (s.getPauseStart() == null || !s.getPauseStart().isAfter(now));
        if (!paused) return null;
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("pauseStart", s.getPauseStart());
        m.put("pauseEnd", s.getPauseEnd());
        m.put("pauseReason", s.getPauseReason());
        return m;
    }

    @Override
    public void runEscalationEvaluationTick() {
        wellbeingService.runEscalationEvaluationTick();
    }
}
