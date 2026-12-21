package ma.emsi.amansenior.schedule.internal;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.identity.SeniorProfileView;
import ma.emsi.amansenior.schedule.DoseMissedEvent;
import ma.emsi.amansenior.schedule.ScheduleModifiedByCaregiverEvent;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.LocalScheduleClock;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
class ScheduleService {

    private static final Duration MAX_CLIENT_CLOCK_SKEW = Duration.ofMinutes(5);
    private static final Set<String> FORM_ICONS = Set.of(
            "TABLET_ROUND", "PILL_OVAL", "CAPSULE", "INHALER", "DROPS", "INJECTION", "PATCH"
    );
    private static final Set<String> FREQUENCIES = Set.of("DAILY", "SPECIFIC_DAYS", "INTERVAL_HOURS");
    private static final Set<String> APPT_STATUSES = Set.of("PLANIFIE", "HONORE", "ANNULE");

    private final MedicationRepository medicationRepository;
    private final DoseEventRepository doseEventRepository;
    private final AppointmentRepository appointmentRepository;
    private final EntityRevisionRepository revisionRepository;
    private final IdentityFacade identityFacade;
    private final ObjectMapper objectMapper;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    ScheduleService(
            MedicationRepository medicationRepository,
            DoseEventRepository doseEventRepository,
            AppointmentRepository appointmentRepository,
            EntityRevisionRepository revisionRepository,
            IdentityFacade identityFacade,
            ObjectMapper objectMapper,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.medicationRepository = medicationRepository;
        this.doseEventRepository = doseEventRepository;
        this.appointmentRepository = appointmentRepository;
        this.revisionRepository = revisionRepository;
        this.identityFacade = identityFacade;
        this.objectMapper = objectMapper;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    record CreateMedicationRequest(
            String name,
            String dosageNote,
            String optionalNote,
            String formIconKey,
            String frequencyType,
            List<Integer> daysOfWeek,
            Short intervalHours,
            List<String> timesOfDay,
            LocalDate startDate,
            LocalDate endDate,
            Boolean clearEndDate,
            Short graceMinutes,
            Short snoozeMinutes,
            String ringtoneKey,
            Boolean notifyCaregiversOnMissed
    ) {}

    record UpdateMedicationRequest(
            String name,
            String dosageNote,
            String optionalNote,
            String formIconKey,
            String frequencyType,
            List<Integer> daysOfWeek,
            Short intervalHours,
            List<String> timesOfDay,
            LocalDate startDate,
            LocalDate endDate,
            Boolean clearEndDate,
            Short graceMinutes,
            Short snoozeMinutes,
            String ringtoneKey,
            Boolean notifyCaregiversOnMissed,
            Long expectedVersion,
            Instant clientUpdatedAt
    ) {}

    record EntityRevisionDto(
            UUID id,
            String entityType,
            UUID entityId,
            long version,
            String snapshotJson,
            UUID displacedBy,
            String reason,
            Instant effectiveClientUpdatedAt,
            Instant createdAt
    ) {}

    record MedicationDto(
            UUID id,
            UUID seniorId,
            String name,
            String dosageNote,
            String optionalNote,
            String formIconKey,
            String frequencyType,
            List<Integer> daysOfWeek,
            Short intervalHours,
            List<String> timesOfDay,
            LocalDate startDate,
            LocalDate endDate,
            short graceMinutes,
            short snoozeMinutes,
            String ringtoneKey,
            boolean notifyCaregiversOnMissed,
            boolean active,
            boolean lastModifiedByCaregiver,
            long version,
            boolean conflictDetected
    ) {}

    record DoseActionRequest(UUID doseId, UUID medicationId, Instant scheduledAt, Instant actionAt) {}

    record DoseEventDto(
            UUID id,
            UUID medicationId,
            UUID seniorId,
            Instant scheduledAt,
            String status,
            short snoozeCount,
            Instant snoozedUntil,
            Instant actionAt
    ) {}

    record CreateAppointmentRequest(
            Instant scheduledAt,
            String location,
            String motif,
            List<Integer> remindOffsetsMinutes
    ) {}

    record UpdateAppointmentRequest(
            Instant scheduledAt,
            String location,
            String motif,
            List<Integer> remindOffsetsMinutes,
            String status,
            Long expectedVersion,
            Instant clientUpdatedAt
    ) {}

    record AppointmentDto(
            UUID id,
            UUID seniorId,
            Instant scheduledAt,
            String location,
            String motif,
            List<Integer> remindOffsetsMinutes,
            String status,
            boolean lastModifiedByCaregiver,
            long version,
            boolean conflictDetected
    ) {}

    @Transactional(readOnly = true)
    List<MedicationDto> listMedications(AuthenticatedPrincipal actor, UUID seniorId) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_MEDICATIONS);
        return medicationRepository.findBySeniorIdAndActiveTrueOrderByCreatedAtAsc(seniorId)
                .stream().map(this::toMedDto).toList();
    }

    @Transactional
    MedicationDto createMedication(AuthenticatedPrincipal actor, UUID seniorId, CreateMedicationRequest req) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_EDIT_REMINDERS);
        if (req.name() == null || req.name().isBlank()) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_NAME", "Medication name is required");
        }
        String freq = req.frequencyType() == null ? "DAILY" : req.frequencyType().toUpperCase();
        if (!FREQUENCIES.contains(freq)) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_FREQUENCY", "Unsupported frequencyType");
        }
        List<String> times = (req.timesOfDay() == null || req.timesOfDay().isEmpty())
                ? List.of("08:00")
                : req.timesOfDay();
        String iconKey = req.formIconKey() == null ? "TABLET_ROUND" : req.formIconKey().toUpperCase();
        if (!FORM_ICONS.contains(iconKey)) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_ICON", "Unsupported formIconKey");
        }

        Instant now = timeProvider.now();
        SeniorProfileView senior = identityFacade.getSeniorProfile(seniorId);
        ZoneId zoneId = ZoneId.of(senior.timezone());
        LocalDate startDate = req.startDate() == null ? timeProvider.todayIn(zoneId) : req.startDate();

        MedicationEntity med = new MedicationEntity();
        med.setId(UUID.randomUUID());
        med.setSeniorId(seniorId);
        med.setName(req.name().trim());
        med.setDosageNote(req.dosageNote());
        med.setOptionalNote(req.optionalNote());
        med.setFormIconKey(iconKey);
        med.setFrequencyType(freq);
        med.setDaysOfWeek(encodeDays(req.daysOfWeek()));
        med.setIntervalHours(req.intervalHours());
        med.setTimesOfDayJson(writeJson(times));
        med.setStartDate(startDate);
        med.setEndDate(req.endDate());
        med.setGraceMinutes(req.graceMinutes() == null ? 60 : req.graceMinutes());
        med.setSnoozeMinutes(req.snoozeMinutes() == null ? 10 : req.snoozeMinutes());
        med.setRingtoneKey(req.ringtoneKey() == null ? "classic_bell" : req.ringtoneKey());
        med.setNotifyCaregiversOnMissed(req.notifyCaregiversOnMissed() == null || req.notifyCaregiversOnMissed());
        med.setActive(true);
        med.setLastModifiedByCaregiver(actor.role() == Role.PROCHE);
        med.setVersion(1);
        med.setCreatedBy(actor.userId());
        med.setUpdatedBy(actor.userId());
        med.setCreatedAt(now);
        med.setUpdatedAt(now);
        medicationRepository.save(med);

        LocalDate today = timeProvider.todayIn(zoneId);
        LocalDate matStart = startDate.isBefore(today.minusDays(1)) ? today.minusDays(1) : startDate;
        materializeForEntity(med, zoneId, matStart, 8);

        if (actor.role() == Role.PROCHE) {
            eventPublisher.publishEvent(new ScheduleModifiedByCaregiverEvent(
                    seniorId, actor.userId(), "MEDICATION", med.getId(), now
            ));
        }
        return toMedDto(med);
    }

    @Transactional
    MedicationDto updateMedication(AuthenticatedPrincipal actor, UUID medicationId, UpdateMedicationRequest req) {
        MedicationEntity med = medicationRepository.findById(medicationId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), med.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);

        Instant now = timeProvider.now();
        Instant effectiveClientTs = clampClientTimestamp(req.clientUpdatedAt(), now);
        boolean conflict = req.expectedVersion() != null && req.expectedVersion() < med.getVersion();

        if (conflict) {
            if (effectiveClientTs.isBefore(med.getUpdatedAt())) {
                // Incoming edit loses LWW: keep server version intact, archive incoming snapshot encrypted!
                saveRevision("MEDICATION", med.getId(), med.getSeniorId(), med.getVersion(),
                        writeJson(req), actor.userId(), "LWW_INCOMING_DISCARDED", effectiveClientTs, now);
                return toMedDto(med, true);
            }
            // Incoming edit wins LWW (or equal): archive displaced server version first!
            saveRevision("MEDICATION", med.getId(), med.getSeniorId(), med.getVersion(),
                    writeJson(toMedDto(med, false)), actor.userId(), "LWW_SERVER_DISPLACED", effectiveClientTs, now);
        }

        if (req.name() != null && !req.name().isBlank()) med.setName(req.name().trim());
        if (req.dosageNote() != null) med.setDosageNote(req.dosageNote().isBlank() ? null : req.dosageNote().trim());
        if (req.optionalNote() != null) med.setOptionalNote(req.optionalNote().isBlank() ? null : req.optionalNote().trim());
        if (req.formIconKey() != null && FORM_ICONS.contains(req.formIconKey().toUpperCase())) {
            med.setFormIconKey(req.formIconKey().toUpperCase());
        }
        if (req.frequencyType() != null && FREQUENCIES.contains(req.frequencyType().toUpperCase())) {
            String nextFreq = req.frequencyType().toUpperCase();
            med.setFrequencyType(nextFreq);
            if (!"SPECIFIC_DAYS".equals(nextFreq)) {
                med.setDaysOfWeek(null);
            }
            if (!"INTERVAL_HOURS".equals(nextFreq)) {
                med.setIntervalHours(null);
            }
        }
        if (req.daysOfWeek() != null) med.setDaysOfWeek(encodeDays(req.daysOfWeek()));
        if (req.intervalHours() != null) med.setIntervalHours(req.intervalHours());
        if (req.timesOfDay() != null && !req.timesOfDay().isEmpty()) med.setTimesOfDayJson(writeJson(req.timesOfDay()));
        if (req.startDate() != null) med.setStartDate(req.startDate());
        if (Boolean.TRUE.equals(req.clearEndDate())) {
            med.setEndDate(null);
        } else if (req.endDate() != null) {
            med.setEndDate(req.endDate());
        }
        if (req.graceMinutes() != null) med.setGraceMinutes(req.graceMinutes());
        if (req.snoozeMinutes() != null) med.setSnoozeMinutes(req.snoozeMinutes());
        if (req.ringtoneKey() != null) med.setRingtoneKey(req.ringtoneKey());
        if (req.notifyCaregiversOnMissed() != null) med.setNotifyCaregiversOnMissed(req.notifyCaregiversOnMissed());

        med.setLastModifiedByCaregiver(actor.role() == Role.PROCHE);
        med.setVersion(med.getVersion() + 1);
        med.setUpdatedBy(actor.userId());
        med.setUpdatedAt(now);

        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(med.getSeniorId()).timezone());
        LocalDate today = timeProvider.todayIn(zoneId);
        materializeForEntity(med, zoneId, today, 8);

        if (actor.role() == Role.PROCHE) {
            eventPublisher.publishEvent(new ScheduleModifiedByCaregiverEvent(
                    med.getSeniorId(), actor.userId(), "MEDICATION", med.getId(), now
            ));
        }
        return toMedDto(med, conflict);
    }

    @Transactional(readOnly = true)
    List<EntityRevisionDto> listMedicationRevisions(AuthenticatedPrincipal actor, UUID medicationId) {
        MedicationEntity med = medicationRepository.findById(medicationId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), med.getSeniorId(), CarePermission.CAN_VIEW_MEDICATIONS);
        return revisionRepository.findByEntityTypeAndEntityIdOrderByCreatedAtDesc("MEDICATION", medicationId)
                .stream().map(this::toRevisionDto).toList();
    }

    @Transactional
    void deactivateMedication(AuthenticatedPrincipal actor, UUID medicationId) {
        MedicationEntity med = medicationRepository.findById(medicationId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), med.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);
        med.setActive(false);
        med.setVersion(med.getVersion() + 1);
        med.setUpdatedBy(actor.userId());
        med.setUpdatedAt(timeProvider.now());
    }

    @Transactional(readOnly = true)
    List<DoseEventDto> listDoses(AuthenticatedPrincipal actor, UUID seniorId, LocalDate from, LocalDate to, String status) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_MEDICATIONS);
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate start = from == null ? timeProvider.todayIn(zoneId).minusDays(7) : from;
        LocalDate end = to == null ? timeProvider.todayIn(zoneId).plusDays(1) : to;
        Instant startUtc = LocalScheduleClock.resolveDailySlot(start, LocalTime.MIDNIGHT, zoneId);
        Instant endUtc = LocalScheduleClock.resolveDailySlot(end.plusDays(1), LocalTime.MIDNIGHT, zoneId);
        return doseEventRepository.findBySeniorIdAndScheduledAtBetweenOrderByScheduledAtAsc(seniorId, startUtc, endUtc)
                .stream()
                .filter(d -> status == null || status.isBlank() || d.getStatus().equalsIgnoreCase(status))
                .map(this::toDoseDto)
                .toList();
    }

    @Transactional
    DoseEventDto markDoseTaken(AuthenticatedPrincipal actor, DoseActionRequest req) {
        DoseEventEntity dose = resolveOrCreateDose(actor, req);
        Instant now = timeProvider.now();
        if (!"PRISE".equals(dose.getStatus())) {
            dose.setStatus("PRISE");
            dose.setActionAt(req.actionAt() != null ? req.actionAt() : now);
            dose.setSnoozedUntil(null);
            dose.setUpdatedAt(now);
        }
        return toDoseDto(dose);
    }

    @Transactional
    DoseEventDto snoozeDose(AuthenticatedPrincipal actor, DoseActionRequest req) {
        DoseEventEntity dose = resolveOrCreateDose(actor, req);
        if ("PRISE".equals(dose.getStatus())) {
            return toDoseDto(dose);
        }
        if (dose.getSnoozeCount() >= 2) {
            throw new DomainException(HttpStatus.UNPROCESSABLE_ENTITY, "MAX_SNOOZE_REACHED", "Maximum 2 snoozes reached");
        }
        MedicationEntity med = medicationRepository.findById(dose.getMedicationId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        Instant now = timeProvider.now();
        dose.setSnoozeCount((short) (dose.getSnoozeCount() + 1));
        dose.setStatus("REPORTEE");
        dose.setSnoozedUntil(now.plus(Duration.ofMinutes(med.getSnoozeMinutes())));
        dose.setActionAt(now);
        dose.setUpdatedAt(now);
        return toDoseDto(dose);
    }

    @Transactional
    int materializeWindow(UUID medicationId, LocalDate startDate, int daysCount) {
        MedicationEntity med = medicationRepository.findById(medicationId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(med.getSeniorId()).timezone());
        return materializeForEntity(med, zoneId, startDate, daysCount);
    }

    @Transactional
    int runMissedDoseEvaluationTick() {
        Instant now = timeProvider.now();
        List<DoseEventEntity> candidates = doseEventRepository.findByStatusInAndMissedAlertTriggeredFalse(
                List.of("PLANIFIEE", "NOTIFIEE", "REPORTEE")
        );
        int transitioned = 0;
        for (DoseEventEntity dose : candidates) {
            MedicationEntity med = medicationRepository.findById(dose.getMedicationId()).orElse(null);
            if (med == null || !med.isActive()) {
                continue;
            }
            Instant baseDue = dose.getSnoozedUntil() != null ? dose.getSnoozedUntil() : dose.getScheduledAt();
            Instant deadline = baseDue.plus(Duration.ofMinutes(med.getGraceMinutes()));
            if (!now.isBefore(deadline)) {
                dose.setStatus("MANQUEE");
                dose.setMissedAlertTriggered(true);
                dose.setUpdatedAt(now);
                transitioned++;
                if (med.isNotifyCaregiversOnMissed()) {
                    eventPublisher.publishEvent(new DoseMissedEvent(
                            dose.getId(), dose.getMedicationId(), dose.getSeniorId(), dose.getScheduledAt(), now
                    ));
                }
            }
        }
        return transitioned;
    }

    @Transactional(readOnly = true)
    List<AppointmentDto> listAppointments(AuthenticatedPrincipal actor, UUID seniorId) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_APPOINTMENTS);
        return appointmentRepository.findBySeniorIdOrderByScheduledAtAsc(seniorId)
                .stream().map(this::toApptDto).toList();
    }

    @Transactional
    AppointmentDto createAppointment(AuthenticatedPrincipal actor, UUID seniorId, CreateAppointmentRequest req) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_EDIT_REMINDERS);
        if (req.scheduledAt() == null || req.location() == null || req.location().isBlank() || req.motif() == null || req.motif().isBlank()) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_APPOINTMENT", "scheduledAt, location, and motif are required");
        }
        Instant now = timeProvider.now();
        AppointmentEntity a = new AppointmentEntity();
        a.setId(UUID.randomUUID());
        a.setSeniorId(seniorId);
        a.setScheduledAt(req.scheduledAt());
        a.setLocation(req.location().trim());
        a.setMotif(req.motif().trim());
        a.setRemindOffsetsJson(writeJson(req.remindOffsetsMinutes() == null ? List.of(1440, 120) : req.remindOffsetsMinutes()));
        a.setStatus("PLANIFIE");
        a.setLastModifiedByCaregiver(actor.role() == Role.PROCHE);
        a.setVersion(1);
        a.setCreatedBy(actor.userId());
        a.setUpdatedBy(actor.userId());
        a.setCreatedAt(now);
        a.setUpdatedAt(now);
        appointmentRepository.save(a);
        return toApptDto(a);
    }

    @Transactional
    AppointmentDto updateAppointment(AuthenticatedPrincipal actor, UUID appointmentId, UpdateAppointmentRequest req) {
        AppointmentEntity a = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "APPOINTMENT_NOT_FOUND", "Appointment not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), a.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);

        Instant now = timeProvider.now();
        Instant effectiveClientTs = clampClientTimestamp(req.clientUpdatedAt(), now);
        boolean conflict = req.expectedVersion() != null && req.expectedVersion() < a.getVersion();

        if (conflict) {
            if (effectiveClientTs.isBefore(a.getUpdatedAt())) {
                saveRevision("APPOINTMENT", a.getId(), a.getSeniorId(), a.getVersion(),
                        writeJson(req), actor.userId(), "LWW_INCOMING_DISCARDED", effectiveClientTs, now);
                return toApptDto(a, true);
            }
            saveRevision("APPOINTMENT", a.getId(), a.getSeniorId(), a.getVersion(),
                    writeJson(toApptDto(a, false)), actor.userId(), "LWW_SERVER_DISPLACED", effectiveClientTs, now);
        }

        if (req.scheduledAt() != null) a.setScheduledAt(req.scheduledAt());
        if (req.location() != null && !req.location().isBlank()) a.setLocation(req.location().trim());
        if (req.motif() != null && !req.motif().isBlank()) a.setMotif(req.motif().trim());
        if (req.remindOffsetsMinutes() != null) a.setRemindOffsetsJson(writeJson(req.remindOffsetsMinutes()));
        if (req.status() != null && APPT_STATUSES.contains(req.status().toUpperCase())) {
            a.setStatus(req.status().toUpperCase());
        }
        a.setLastModifiedByCaregiver(actor.role() == Role.PROCHE);
        a.setVersion(a.getVersion() + 1);
        a.setUpdatedBy(actor.userId());
        a.setUpdatedAt(now);
        return toApptDto(a, conflict);
    }

    @Transactional(readOnly = true)
    List<EntityRevisionDto> listAppointmentRevisions(AuthenticatedPrincipal actor, UUID appointmentId) {
        AppointmentEntity a = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "APPOINTMENT_NOT_FOUND", "Appointment not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), a.getSeniorId(), CarePermission.CAN_VIEW_APPOINTMENTS);
        return revisionRepository.findByEntityTypeAndEntityIdOrderByCreatedAtDesc("APPOINTMENT", appointmentId)
                .stream().map(this::toRevisionDto).toList();
    }

    @Transactional
    void cancelAppointment(AuthenticatedPrincipal actor, UUID appointmentId) {
        AppointmentEntity a = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "APPOINTMENT_NOT_FOUND", "Appointment not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), a.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);
        a.setStatus("ANNULE");
        a.setVersion(a.getVersion() + 1);
        a.setUpdatedBy(actor.userId());
        a.setUpdatedAt(timeProvider.now());
    }

    @Transactional(readOnly = true)
    Map<String, Object> syncSeniorSchedule(AuthenticatedPrincipal actor, UUID seniorId, Instant since) {
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.CAN_VIEW_MEDICATIONS);
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate today = timeProvider.todayIn(zoneId);
        Instant startUtc = LocalScheduleClock.resolveDailySlot(today.minusDays(1), LocalTime.MIDNIGHT, zoneId);
        Instant endUtc = LocalScheduleClock.resolveDailySlot(today.plusDays(8), LocalTime.MIDNIGHT, zoneId);

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("syncedAtUtc", timeProvider.now().toString());
        payload.put("medications", medicationRepository.findBySeniorIdAndActiveTrueOrderByCreatedAtAsc(seniorId)
                .stream()
                .filter(m -> since == null || !m.getUpdatedAt().isBefore(since))
                .map(this::toMedDto)
                .toList());
        payload.put("doses", doseEventRepository.findBySeniorIdAndScheduledAtBetweenOrderByScheduledAtAsc(seniorId, startUtc, endUtc)
                .stream()
                .filter(d -> since == null || !d.getUpdatedAt().isBefore(since))
                .map(this::toDoseDto)
                .toList());
        payload.put("appointments", appointmentRepository.findBySeniorIdOrderByScheduledAtAsc(seniorId)
                .stream()
                .filter(a -> since == null || !a.getUpdatedAt().isBefore(since))
                .map(this::toApptDto)
                .toList());
        return payload;
    }

    private DoseEventEntity resolveOrCreateDose(AuthenticatedPrincipal actor, DoseActionRequest req) {
        if (req.doseId() != null) {
            DoseEventEntity found = doseEventRepository.findById(req.doseId())
                    .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "DOSE_NOT_FOUND", "Dose not found"));
            identityFacade.assertAccess(actor.userId(), actor.role(), found.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);
            return found;
        }
        if (req.medicationId() == null || req.scheduledAt() == null) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "DOSE_KEY_REQUIRED", "doseId or (medicationId, scheduledAt) required");
        }
        MedicationEntity med = medicationRepository.findById(req.medicationId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "MEDICATION_NOT_FOUND", "Medication not found"));
        identityFacade.assertAccess(actor.userId(), actor.role(), med.getSeniorId(), CarePermission.CAN_EDIT_REMINDERS);
        return doseEventRepository.findByMedicationIdAndScheduledAt(med.getId(), req.scheduledAt())
                .orElseGet(() -> {
                    DoseEventEntity created = new DoseEventEntity();
                    created.setId(UUID.randomUUID());
                    created.setMedicationId(med.getId());
                    created.setSeniorId(med.getSeniorId());
                    created.setScheduledAt(req.scheduledAt());
                    created.setStatus("PLANIFIEE");
                    created.setUpdatedAt(timeProvider.now());
                    return doseEventRepository.save(created);
                });
    }

    private int materializeForEntity(MedicationEntity med, ZoneId zoneId, LocalDate startDate, int daysCount) {
        List<String> times = readStringList(med.getTimesOfDayJson());
        List<LocalTime> dailyTimes = resolveDailyLocalTimes(med, times);
        Set<Integer> allowedDays = decodeDays(med.getDaysOfWeek());
        Instant now = timeProvider.now();
        int created = 0;

        for (int i = 0; i < daysCount; i++) {
            LocalDate date = startDate.plusDays(i);
            if (date.isBefore(med.getStartDate())) continue;
            if (med.getEndDate() != null && date.isAfter(med.getEndDate())) continue;
            if ("SPECIFIC_DAYS".equals(med.getFrequencyType()) && !allowedDays.isEmpty()
                    && !allowedDays.contains(date.getDayOfWeek().getValue())) {
                continue;
            }
            for (LocalTime localTime : dailyTimes) {
                Instant slotUtc = LocalScheduleClock.resolveDailySlot(date, localTime, zoneId);
                if (doseEventRepository.findByMedicationIdAndScheduledAt(med.getId(), slotUtc).isEmpty()) {
                    DoseEventEntity d = new DoseEventEntity();
                    d.setId(UUID.randomUUID());
                    d.setMedicationId(med.getId());
                    d.setSeniorId(med.getSeniorId());
                    d.setScheduledAt(slotUtc);
                    d.setStatus("PLANIFIEE");
                    d.setUpdatedAt(now);
                    doseEventRepository.save(d);
                    created++;
                }
            }
        }
        return created;
    }

    private List<LocalTime> resolveDailyLocalTimes(MedicationEntity med, List<String> rawTimes) {
        if ("INTERVAL_HOURS".equals(med.getFrequencyType())
                && med.getIntervalHours() != null
                && med.getIntervalHours() > 0) {
            LocalTime first = rawTimes.isEmpty() ? LocalTime.of(8, 0) : LocalTime.parse(rawTimes.get(0).trim());
            int stepMinutes = med.getIntervalHours() * 60;
            int cursor = first.getHour() * 60 + first.getMinute();
            java.util.ArrayList<LocalTime> expanded = new java.util.ArrayList<>();
            while (cursor < 24 * 60) {
                expanded.add(LocalTime.of(cursor / 60, cursor % 60));
                cursor += stepMinutes;
            }
            return expanded;
        }
        return rawTimes.stream().map(t -> LocalTime.parse(t.trim())).toList();
    }

    MedicationDto toMedDto(MedicationEntity m) {
        return toMedDto(m, false);
    }

    MedicationDto toMedDto(MedicationEntity m, boolean conflictDetected) {
        return new MedicationDto(
                m.getId(), m.getSeniorId(), m.getName(), m.getDosageNote(), m.getOptionalNote(),
                m.getFormIconKey(), m.getFrequencyType(),
                decodeDays(m.getDaysOfWeek()).stream().sorted().toList(),
                m.getIntervalHours(), readStringList(m.getTimesOfDayJson()),
                m.getStartDate(), m.getEndDate(), m.getGraceMinutes(), m.getSnoozeMinutes(),
                m.getRingtoneKey(), m.isNotifyCaregiversOnMissed(), m.isActive(),
                m.isLastModifiedByCaregiver(), m.getVersion(), conflictDetected
        );
    }

    DoseEventDto toDoseDto(DoseEventEntity d) {
        return new DoseEventDto(
                d.getId(), d.getMedicationId(), d.getSeniorId(), d.getScheduledAt(),
                d.getStatus(), d.getSnoozeCount(), d.getSnoozedUntil(), d.getActionAt()
        );
    }

    AppointmentDto toApptDto(AppointmentEntity a) {
        return toApptDto(a, false);
    }

    AppointmentDto toApptDto(AppointmentEntity a, boolean conflictDetected) {
        return new AppointmentDto(
                a.getId(), a.getSeniorId(), a.getScheduledAt(), a.getLocation(), a.getMotif(),
                readIntList(a.getRemindOffsetsJson()), a.getStatus(), a.isLastModifiedByCaregiver(),
                a.getVersion(), conflictDetected
        );
    }

    private Instant clampClientTimestamp(Instant clientUpdatedAt, Instant serverNow) {
        if (clientUpdatedAt == null) {
            return serverNow;
        }
        Instant maxAllowed = serverNow.plus(MAX_CLIENT_CLOCK_SKEW);
        return clientUpdatedAt.isAfter(maxAllowed) ? maxAllowed : clientUpdatedAt;
    }

    private void saveRevision(
            String entityType,
            UUID entityId,
            UUID seniorId,
            long version,
            String snapshotJson,
            UUID displacedBy,
            String reason,
            Instant effectiveClientTs,
            Instant now
    ) {
        EntityRevisionEntity rev = new EntityRevisionEntity();
        rev.setId(UUID.randomUUID());
        rev.setEntityType(entityType);
        rev.setEntityId(entityId);
        rev.setSeniorId(seniorId);
        rev.setVersion(version);
        rev.setSnapshotJson(snapshotJson);
        rev.setDisplacedBy(displacedBy);
        rev.setReason(reason);
        rev.setEffectiveClientUpdatedAt(effectiveClientTs);
        rev.setCreatedAt(now);
        revisionRepository.save(rev);
    }

    private EntityRevisionDto toRevisionDto(EntityRevisionEntity r) {
        return new EntityRevisionDto(
                r.getId(), r.getEntityType(), r.getEntityId(), r.getVersion(),
                r.getSnapshotJson(), r.getDisplacedBy(), r.getReason(),
                r.getEffectiveClientUpdatedAt(), r.getCreatedAt()
        );
    }

    private String encodeDays(List<Integer> days) {
        if (days == null || days.isEmpty()) return null;
        return days.stream().map(String::valueOf).collect(Collectors.joining(","));
    }

    private Set<Integer> decodeDays(String csv) {
        if (csv == null || csv.isBlank()) return Set.of();
        return Arrays.stream(csv.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .map(Integer::parseInt)
                .collect(Collectors.toSet());
    }

    private String writeJson(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException("Failed to serialize JSON", e);
        }
    }

    private List<String> readStringList(String json) {
        try {
            return objectMapper.readValue(json, new TypeReference<>() {});
        } catch (Exception e) {
            return List.of("08:00");
        }
    }

    private List<Integer> readIntList(String json) {
        try {
            return objectMapper.readValue(json, new TypeReference<>() {});
        } catch (Exception e) {
            return List.of(1440, 120);
        }
    }
}
