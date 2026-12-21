package ma.emsi.amansenior.wellbeing.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.LocalScheduleClock;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import ma.emsi.amansenior.wellbeing.AlertCaseAcknowledgedEvent;
import ma.emsi.amansenior.wellbeing.AlertCaseResolvedEvent;
import ma.emsi.amansenior.wellbeing.EscalationStepTriggeredEvent;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
class WellbeingService {

    private static final int UNDO_WINDOW_SECONDS = 60;
    private static final Set<String> MOODS = Set.of("GOOD", "NEUTRAL", "TIRED");
    private static final Set<String> SOURCES = Set.of("BUTTON", "VOICE", "OFFLINE_SYNC");

    private final WellbeingSettingsRepository settingsRepository;
    private final DailyCheckinRepository checkinRepository;
    private final AlertCaseRepository alertCaseRepository;
    private final IdentityFacade identityFacade;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    WellbeingService(
            WellbeingSettingsRepository settingsRepository,
            DailyCheckinRepository checkinRepository,
            AlertCaseRepository alertCaseRepository,
            IdentityFacade identityFacade,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.settingsRepository = settingsRepository;
        this.checkinRepository = checkinRepository;
        this.alertCaseRepository = alertCaseRepository;
        this.identityFacade = identityFacade;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    record CheckinRequest(LocalDate localDate, Instant confirmedAtUtc, String mood, String source) {}

    record CheckinResponse(
            UUID id,
            UUID seniorId,
            LocalDate localDate,
            Instant confirmedAtUtc,
            String mood,
            String source,
            long undoAllowedSeconds
    ) {}

    record WellbeingSettingsDto(
            UUID seniorId,
            LocalTime windowStartTime,
            LocalTime deadlineTime,
            short graceMinutes,
            short escalationStepMinutes,
            Instant pauseStart,
            Instant pauseEnd,
            String pauseReason,
            Boolean clearPause
    ) {}

    record ResolveAlertRequest(String resolutionNote) {}

    record AlertCaseDto(
            UUID id,
            UUID seniorId,
            String alertType,
            LocalDate localDate,
            String status,
            short currentEscalationLevel,
            Instant lastEscalatedAt,
            UUID acknowledgedBy,
            Instant acknowledgedAt,
            UUID resolvedBy,
            Instant resolvedAt,
            String resolutionNote
    ) {}

    @Transactional
    CheckinResponse confirmCheckin(AuthenticatedPrincipal actor, UUID seniorId, CheckinRequest req) {
        if (actor.role() != Role.SENIOR || !actor.userId().equals(seniorId)) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only the senior can confirm their daily check-in");
        }
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        Instant now = timeProvider.now();
        LocalDate localDate = (req != null && req.localDate() != null) ? req.localDate() : timeProvider.todayIn(zoneId);
        String source = (req != null && req.source() != null && SOURCES.contains(req.source().toUpperCase()))
                ? req.source().toUpperCase()
                : "BUTTON";
        String mood = (req != null && req.mood() != null && MOODS.contains(req.mood().toUpperCase()))
                ? req.mood().toUpperCase()
                : null;

        DailyCheckinEntity entity = checkinRepository.findBySeniorIdAndLocalDate(seniorId, localDate)
                .map(existing -> {
                    if (mood != null) existing.setMood(mood);
                    return existing;
                })
                .orElseGet(() -> {
                    DailyCheckinEntity created = new DailyCheckinEntity();
                    created.setId(UUID.randomUUID());
                    created.setSeniorId(seniorId);
                    created.setLocalDate(localDate);
                    created.setConfirmedAt(now);
                    created.setMood(mood);
                    created.setSource(source);
                    return checkinRepository.save(created);
                });

        // Review Focus #1: late offline check-in auto-resolves any open/acknowledged ABSENCE alert!
        alertCaseRepository.findBySeniorIdAndLocalDateAndAlertType(seniorId, localDate, "ABSENCE")
                .filter(a -> !"RESOLVED".equals(a.getStatus()))
                .ifPresent(alert -> {
                    alert.setStatus("RESOLVED");
                    alert.setResolvedBy(seniorId);
                    alert.setResolvedAt(now);
                    alert.setResolutionNote("AUTO_RESOLVED_BY_SENIOR_CHECKIN");
                    eventPublisher.publishEvent(new AlertCaseResolvedEvent(
                            alert.getId(), seniorId, "AUTO_RESOLVED_BY_SENIOR_CHECKIN", now
                    ));
                });

        long elapsed = Math.max(0, Duration.between(entity.getConfirmedAt(), now).getSeconds());
        long remaining = Math.max(0, UNDO_WINDOW_SECONDS - elapsed);
        return new CheckinResponse(
                entity.getId(), entity.getSeniorId(), entity.getLocalDate(),
                entity.getConfirmedAt(), entity.getMood(), entity.getSource(), remaining
        );
    }

    @Transactional
    void undoTodayCheckin(AuthenticatedPrincipal actor, UUID seniorId) {
        if (actor.role() != Role.SENIOR || !actor.userId().equals(seniorId)) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only the senior can undo their check-in");
        }
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate today = timeProvider.todayIn(zoneId);
        DailyCheckinEntity entity = checkinRepository.findBySeniorIdAndLocalDate(seniorId, today)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "CHECKIN_NOT_FOUND", "No check-in for today"));

        long elapsed = Duration.between(entity.getConfirmedAt(), timeProvider.now()).getSeconds();
        if (elapsed > UNDO_WINDOW_SECONDS) {
            throw new DomainException(HttpStatus.CONFLICT, "UNDO_WINDOW_EXPIRED", "60-second undo window has expired");
        }
        checkinRepository.delete(entity);
    }

    @Transactional(readOnly = true)
    List<CheckinResponse> listCheckins(AuthenticatedPrincipal actor, UUID seniorId, LocalDate from, LocalDate to) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_CHECKINS);
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate end = to == null ? timeProvider.todayIn(zoneId) : to;
        LocalDate start = from == null ? end.minusDays(30) : from;
        return checkinRepository.findBySeniorIdAndLocalDateBetweenOrderByLocalDateDesc(seniorId, start, end)
                .stream()
                .map(c -> new CheckinResponse(c.getId(), c.getSeniorId(), c.getLocalDate(), c.getConfirmedAt(), c.getMood(), c.getSource(), 0))
                .toList();
    }

    @Transactional(readOnly = true)
    WellbeingSettingsDto getSettings(AuthenticatedPrincipal actor, UUID seniorId) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_CHECKINS);
        return toDto(loadOrDefaultSettings(seniorId));
    }

    @Transactional
    WellbeingSettingsDto updateSettings(AuthenticatedPrincipal actor, UUID seniorId, WellbeingSettingsDto req) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_EDIT_REMINDERS);
        WellbeingSettingsEntity s = loadOrDefaultSettings(seniorId);
        if (req.windowStartTime() != null) s.setWindowStartTime(req.windowStartTime());
        if (req.deadlineTime() != null) s.setDeadlineTime(req.deadlineTime());
        if (req.graceMinutes() > 0) s.setGraceMinutes(req.graceMinutes());
        if (req.escalationStepMinutes() > 0) s.setEscalationStepMinutes(req.escalationStepMinutes());
        if (req.pauseEnd() != null) {
            Instant effectiveStart = req.pauseStart() == null ? timeProvider.now() : req.pauseStart();
            if (!req.pauseEnd().isAfter(effectiveStart)) {
                throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_PAUSE_WINDOW", "pauseEnd must be strictly after pauseStart");
            }
            s.setPauseStart(effectiveStart);
            s.setPauseEnd(req.pauseEnd());
            s.setPauseReason(req.pauseReason());
        } else if (Boolean.TRUE.equals(req.clearPause())) {
            s.setPauseStart(null);
            s.setPauseEnd(null);
            s.setPauseReason(null);
        }
        s.setUpdatedAt(timeProvider.now());
        return toDto(settingsRepository.save(s));
    }

    @Transactional
    AlertCaseDto acknowledgeAlert(AuthenticatedPrincipal actor, UUID alertId) {
        AlertCaseEntity alert = alertCaseRepository.findById(alertId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "ALERT_NOT_FOUND", "Alert case not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), alert.getSeniorId(), CarePermission.RECEIVES_ABSENCE_ALERTS);
        Instant now = timeProvider.now();
        if ("OPEN".equals(alert.getStatus())) {
            alert.setStatus("ACKNOWLEDGED");
            alert.setAcknowledgedBy(actor.userId());
            alert.setAcknowledgedAt(now);
            eventPublisher.publishEvent(new AlertCaseAcknowledgedEvent(alert.getId(), alert.getSeniorId(), actor.userId(), now));
        }
        return toAlertDto(alert);
    }

    @Transactional
    AlertCaseDto resolveAlert(AuthenticatedPrincipal actor, UUID alertId, ResolveAlertRequest req) {
        AlertCaseEntity alert = alertCaseRepository.findById(alertId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "ALERT_NOT_FOUND", "Alert case not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), alert.getSeniorId(), CarePermission.RECEIVES_ABSENCE_ALERTS);
        Instant now = timeProvider.now();
        alert.setStatus("RESOLVED");
        alert.setResolvedBy(actor.userId());
        alert.setResolvedAt(now);
        alert.setResolutionNote(req == null ? null : req.resolutionNote());
        eventPublisher.publishEvent(new AlertCaseResolvedEvent(alert.getId(), alert.getSeniorId(), alert.getResolutionNote(), now));
        return toAlertDto(alert);
    }

    @Transactional
    void runEscalationEvaluationTick() {
        Instant now = timeProvider.now();
        for (UUID seniorId : identityFacade.getAllActiveSeniorIds()) {
            evaluateSenior(seniorId, now);
        }
    }

    private void evaluateSenior(UUID seniorId, Instant now) {
        WellbeingSettingsEntity settings = loadOrDefaultSettings(seniorId);
        // Pause mode suppression (RF-3.4)
        if (settings.getPauseEnd() != null && settings.getPauseEnd().isAfter(now)
                && (settings.getPauseStart() == null || !settings.getPauseStart().isAfter(now))) {
            return;
        }
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate localDate = now.atZone(zoneId).toLocalDate();

        if (checkinRepository.findBySeniorIdAndLocalDate(seniorId, localDate).isPresent()) {
            return;
        }

        Instant deadlineUtc = LocalScheduleClock.resolveDailySlot(localDate, settings.getDeadlineTime(), zoneId);
        Instant graceEndUtc = deadlineUtc.plus(Duration.ofMinutes(settings.getGraceMinutes()));
        if (now.isBefore(graceEndUtc)) {
            return;
        }

        List<UUID> rankedRecipients = identityFacade.getRankedAlertRecipientIds(seniorId, CarePermission.RECEIVES_ABSENCE_ALERTS);
        if (rankedRecipients.isEmpty()) {
            return;
        }

        AlertCaseEntity existing = alertCaseRepository
                .findBySeniorIdAndLocalDateAndAlertType(seniorId, localDate, "ABSENCE")
                .orElse(null);

        if (existing == null) {
            AlertCaseEntity created = new AlertCaseEntity();
            created.setId(UUID.randomUUID());
            created.setSeniorId(seniorId);
            created.setAlertType("ABSENCE");
            created.setLocalDate(localDate);
            created.setStatus("OPEN");
            created.setCurrentEscalationLevel((short) 1);
            created.setLastEscalatedAt(now);
            created.setCreatedAt(now);
            alertCaseRepository.save(created);
            eventPublisher.publishEvent(new EscalationStepTriggeredEvent(
                    created.getId(), seniorId, 1, List.of(rankedRecipients.get(0)), now
            ));
            return;
        }

        // RG-4: once ACKNOWLEDGED or RESOLVED, escalation stops immediately!
        if (!"OPEN".equals(existing.getStatus()) || existing.getCurrentEscalationLevel() >= 3) {
            return;
        }

        Instant nextEscalationAt = existing.getLastEscalatedAt()
                .plus(Duration.ofMinutes(settings.getEscalationStepMinutes()));
        if (now.isBefore(nextEscalationAt)) {
            return;
        }

        int nextLevel = existing.getCurrentEscalationLevel() + 1;
        existing.setCurrentEscalationLevel((short) nextLevel);
        existing.setLastEscalatedAt(now);

        List<UUID> targets = nextLevel == 2
                ? (rankedRecipients.size() >= 2 ? List.of(rankedRecipients.get(1)) : rankedRecipients)
                : rankedRecipients;
        eventPublisher.publishEvent(new EscalationStepTriggeredEvent(
                existing.getId(), seniorId, nextLevel, targets, now
        ));
    }

    WellbeingSettingsEntity loadOrDefaultSettings(UUID seniorId) {
        return settingsRepository.findById(seniorId).orElseGet(() -> {
            WellbeingSettingsEntity s = new WellbeingSettingsEntity();
            s.setSeniorId(seniorId);
            s.setUpdatedAt(timeProvider.now());
            return settingsRepository.save(s);
        });
    }

    private WellbeingSettingsDto toDto(WellbeingSettingsEntity s) {
        return new WellbeingSettingsDto(
                s.getSeniorId(), s.getWindowStartTime(), s.getDeadlineTime(),
                s.getGraceMinutes(), s.getEscalationStepMinutes(),
                s.getPauseStart(), s.getPauseEnd(), s.getPauseReason(),
                null
        );
    }

    private AlertCaseDto toAlertDto(AlertCaseEntity a) {
        return new AlertCaseDto(
                a.getId(), a.getSeniorId(), a.getAlertType(), a.getLocalDate(), a.getStatus(),
                a.getCurrentEscalationLevel(), a.getLastEscalatedAt(),
                a.getAcknowledgedBy(), a.getAcknowledgedAt(),
                a.getResolvedBy(), a.getResolvedAt(), a.getResolutionNote()
        );
    }
}
