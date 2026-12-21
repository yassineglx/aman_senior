package ma.emsi.amansenior.schedule.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.schedule.ScheduleFacade;
import ma.emsi.amansenior.shared.LocalScheduleClock;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
class DefaultScheduleFacade implements ScheduleFacade {

    private final ScheduleService scheduleService;
    private final MedicationRepository medicationRepository;
    private final DoseEventRepository doseEventRepository;
    private final AppointmentRepository appointmentRepository;
    private final IdentityFacade identityFacade;
    private final TimeProvider timeProvider;

    DefaultScheduleFacade(
            ScheduleService scheduleService,
            MedicationRepository medicationRepository,
            DoseEventRepository doseEventRepository,
            AppointmentRepository appointmentRepository,
            IdentityFacade identityFacade,
            TimeProvider timeProvider
    ) {
        this.scheduleService = scheduleService;
        this.medicationRepository = medicationRepository;
        this.doseEventRepository = doseEventRepository;
        this.appointmentRepository = appointmentRepository;
        this.identityFacade = identityFacade;
        this.timeProvider = timeProvider;
    }

    @Override
    @Transactional(readOnly = true)
    public Map<String, Object> exportSeniorScheduleData(UUID seniorId) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("medications", medicationRepository.findBySeniorIdOrderByCreatedAtAsc(seniorId)
                .stream().map(scheduleService::toMedDto).toList());
        data.put("appointments", appointmentRepository.findBySeniorIdOrderByScheduledAtAsc(seniorId)
                .stream().map(scheduleService::toApptDto).toList());
        return data;
    }

    @Override
    @Transactional(readOnly = true)
    public TodayDosesSummaryDto getTodayDosesSummary(UUID seniorId, LocalDate localDate) {
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        Instant startUtc = LocalScheduleClock.resolveDailySlot(localDate, LocalTime.MIDNIGHT, zoneId);
        Instant endUtc = LocalScheduleClock.resolveDailySlot(localDate.plusDays(1), LocalTime.MIDNIGHT, zoneId);
        List<DoseEventEntity> doses = doseEventRepository
                .findBySeniorIdAndScheduledAtBetweenOrderByScheduledAtAsc(seniorId, startUtc, endUtc);
        int taken = (int) doses.stream().filter(d -> "PRISE".equals(d.getStatus())).count();
        int missed = (int) doses.stream().filter(d -> "MANQUEE".equals(d.getStatus())).count();
        int total = doses.size();
        int pending = total - taken - missed;
        int adherence = total == 0 ? 100 : (int) Math.round((taken * 100.0) / Math.max(1, taken + missed));
        return new TodayDosesSummaryDto(taken, missed, pending, total, adherence);
    }

    @Override
    @Transactional(readOnly = true)
    public List<Map<String, Object>> listActiveMedicationsSummary(UUID seniorId) {
        return medicationRepository.findBySeniorIdAndActiveTrueOrderByCreatedAtAsc(seniorId).stream()
                .map(m -> {
                    ScheduleService.MedicationDto dto = scheduleService.toMedDto(m);
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("id", dto.id());
                    row.put("name", dto.name());
                    row.put("dosageNote", dto.dosageNote());
                    row.put("optionalNote", dto.optionalNote());
                    row.put("formIconKey", dto.formIconKey());
                    row.put("frequencyType", dto.frequencyType());
                    row.put("daysOfWeek", dto.daysOfWeek());
                    row.put("intervalHours", dto.intervalHours());
                    row.put("timesOfDay", dto.timesOfDay());
                    row.put("startDate", dto.startDate() == null ? null : dto.startDate().toString());
                    row.put("endDate", dto.endDate() == null ? null : dto.endDate().toString());
                    row.put("graceMinutes", dto.graceMinutes());
                    row.put("snoozeMinutes", dto.snoozeMinutes());
                    row.put("notifyCaregiversOnMissed", dto.notifyCaregiversOnMissed());
                    row.put("lastModifiedByCaregiver", dto.lastModifiedByCaregiver());
                    row.put("version", dto.version());
                    return row;
                }).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<Map<String, Object>> listUpcomingAppointmentsSummary(UUID seniorId) {
        return appointmentRepository.findBySeniorIdAndScheduledAtAfterOrderByScheduledAtAsc(
                        seniorId, timeProvider.now().minusSeconds(3600))
                .stream()
                .filter(a -> !"ANNULE".equals(a.getStatus()))
                .map(a -> {
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("id", a.getId());
                    row.put("scheduledAt", a.getScheduledAt().toString());
                    row.put("location", a.getLocation());
                    row.put("motif", a.getMotif());
                    row.put("status", a.getStatus());
                    return row;
                }).toList();
    }

    @Override
    public int materializeWindow(UUID medicationId, LocalDate startDate, int daysCount) {
        return scheduleService.materializeWindow(medicationId, startDate, daysCount);
    }

    @Override
    public int runMissedDoseEvaluationTick() {
        return scheduleService.runMissedDoseEvaluationTick();
    }

    @Override
    @Transactional(readOnly = true)
    public AdherenceStatsDto computeAdherenceStats(UUID seniorId, int days) {
        int window = days == 30 ? 30 : 7;
        ZoneId zoneId = ZoneId.of(identityFacade.getSeniorProfile(seniorId).timezone());
        LocalDate today = timeProvider.todayIn(zoneId);
        LocalDate start = today.minusDays(window - 1L);
        Instant startUtc = LocalScheduleClock.resolveDailySlot(start, LocalTime.MIDNIGHT, zoneId);
        Instant endUtc = LocalScheduleClock.resolveDailySlot(today.plusDays(1), LocalTime.MIDNIGHT, zoneId);
        List<DoseEventEntity> doses = doseEventRepository
                .findBySeniorIdAndScheduledAtBetweenOrderByScheduledAtAsc(seniorId, startUtc, endUtc);

        int taken = 0;
        int missed = 0;
        int pending = 0;
        Map<LocalDate, int[]> perDay = new LinkedHashMap<>();
        for (int i = 0; i < window; i++) {
            perDay.put(start.plusDays(i), new int[3]);
        }
        for (DoseEventEntity d : doses) {
            LocalDate day = d.getScheduledAt().atZone(zoneId).toLocalDate();
            int[] bucket = perDay.computeIfAbsent(day, k -> new int[3]);
            if ("PRISE".equals(d.getStatus())) {
                taken++;
                bucket[0]++;
            } else if ("MANQUEE".equals(d.getStatus())) {
                missed++;
                bucket[1]++;
            } else {
                pending++;
                bucket[2]++;
            }
        }
        int rate = (taken + missed) == 0 ? 100 : (int) Math.round((taken * 100.0) / (taken + missed));
        List<Map<String, Object>> breakdown = perDay.entrySet().stream()
                .map(e -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("date", e.getKey().toString());
                    m.put("taken", e.getValue()[0]);
                    m.put("missed", e.getValue()[1]);
                    m.put("pending", e.getValue()[2]);
                    return m;
                }).toList();
        return new AdherenceStatsDto(window, taken, missed, pending, rate, breakdown);
    }
}
