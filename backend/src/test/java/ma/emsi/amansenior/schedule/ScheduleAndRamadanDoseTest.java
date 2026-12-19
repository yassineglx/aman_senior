package ma.emsi.amansenior.schedule;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import ma.emsi.amansenior.shared.MutableTimeProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@RecordApplicationEvents
class ScheduleAndRamadanDoseTest {

    private static final ZoneId CASABLANCA = ZoneId.of("Africa/Casablanca");

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private MutableTimeProvider timeProvider;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private ScheduleFacade scheduleFacade;
    @Autowired private ApplicationEvents events;

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    private record Actor(UUID id, String token) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior " + phone,
                                "phone", phone,
                                "pin", "1234",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    private Actor registerAndLinkCaregiver(Actor senior, String email, boolean canEdit) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Caregiver",
                                "email", email,
                                "password", "StrongPass123!",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated());
        String code = verificationCodeSink.getLastCodeFor(email).orElseThrow();
        mockMvc.perform(post("/api/v1/auth/verify-email")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("email", email, "code", code))))
                .andExpect(status().isOk());
        MvcResult login = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", email, "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode lj = objectMapper.readTree(login.getResponse().getContentAsString());
        Actor cg = new Actor(UUID.fromString(lj.get("user").get("id").asText()), lj.get("accessToken").asText());

        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String invCode = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + cg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", invCode))))
                .andExpect(status().isOk())
                .andReturn();
        String linkId = objectMapper.readTree(acc.getResponse().getContentAsString()).get("id").asText();
        mockMvc.perform(post("/api/v1/links/" + linkId + "/confirm")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("accept", true))))
                .andExpect(status().isOk());
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "canViewCheckins", false,
                                "canViewMedications", true,
                                "canViewAppointments", true,
                                "canEditReminders", canEdit,
                                "receivesAbsenceAlerts", false,
                                "receivesMissedDoseAlerts", true,
                                "receivesHelpRequests", false,
                                "escalationRank", 1
                        ))))
                .andExpect(status().isOk());
        return cg;
    }

    @Test
    void encryptsMedicationAndAppointmentsEnforcesSnoozeLimitAndSingleMissedEvent() throws Exception {
        Actor senior = registerSenior("+212661000001");
        Actor editorCg = registerAndLinkCaregiver(senior, "sched.editor@amansenior.ma", true);

        LocalDate today = timeProvider.todayIn(CASABLANCA);
        // Create daily medication with 2 doses
        MvcResult medRes = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + editorCg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Simvastatine Secret",
                                "dosageNote", "5 mg apres diner",
                                "optionalNote", "Avec un verre d'eau",
                                "formIconKey", "TABLET_ROUND",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00", "20:00"),
                                "startDate", today.minusDays(1).toString(),
                                "graceMinutes", 60,
                                "snoozeMinutes", 10,
                                "notifyCaregiversOnMissed", true
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Simvastatine Secret"))
                .andExpect(jsonPath("$.lastModifiedByCaregiver").value(true))
                .andReturn();
        String medId = objectMapper.readTree(medRes.getResponse().getContentAsString()).get("id").asText();

        // Confirm raw DB column is AES-256-GCM encrypted (v1:...) and holds zero plaintext
        String rawNameEnc = jdbcTemplate.queryForObject(
                "SELECT name_enc FROM medications WHERE id = ?", String.class, UUID.fromString(medId));
        assertThat(rawNameEnc).startsWith("v1:").doesNotContain("Simvastatine");

        // Fetch materialized doses
        MvcResult dosesRes = mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/doses")
                        .header("Authorization", "Bearer " + senior.token())
                        .param("from", today.toString())
                        .param("to", today.plusDays(1).toString()))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode doses = objectMapper.readTree(dosesRes.getResponse().getContentAsString());
        assertThat(doses.size()).isGreaterThanOrEqualTo(4);
        String scheduledAt0 = doses.get(0).get("scheduledAt").asText();
        String scheduledAt1 = doses.get(1).get("scheduledAt").asText();

        // Idempotent /doses/taken twice -> 200 OK PRISE
        Map<String, Object> takeReq = Map.of(
                "medicationId", medId,
                "scheduledAt", scheduledAt0,
                "actionAt", timeProvider.now().toString()
        );
        mockMvc.perform(post("/api/v1/doses/taken")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(takeReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PRISE"));
        mockMvc.perform(post("/api/v1/doses/taken")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(takeReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PRISE"));

        // Max 2 snoozes allowed, 3rd returns 422 MAX_SNOOZE_REACHED
        Map<String, Object> snoozeReq = Map.of("medicationId", medId, "scheduledAt", scheduledAt1);
        mockMvc.perform(post("/api/v1/doses/snooze")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(snoozeReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("REPORTEE"))
                .andExpect(jsonPath("$.snoozeCount").value(1));
        mockMvc.perform(post("/api/v1/doses/snooze")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(snoozeReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.snoozeCount").value(2));
        mockMvc.perform(post("/api/v1/doses/snooze")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(snoozeReq)))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.errorCode").value("MAX_SNOOZE_REACHED"));

        // Missed dose tick transitions overdue dose ONCE and only once (RG-3), regardless of wall-clock test run hour
        Instant base = Instant.parse(scheduledAt1);
        if (timeProvider.now().isAfter(base)) {
            base = timeProvider.now();
        }
        Instant overdueTime = base.plus(Duration.ofMinutes(95));
        timeProvider.advanceBy(Duration.between(timeProvider.now(), overdueTime));
        int first = scheduleFacade.runMissedDoseEvaluationTick();
        int second = scheduleFacade.runMissedDoseEvaluationTick();
        assertThat(first).isGreaterThanOrEqualTo(1);
        assertThat(second).isEqualTo(0);

        long missedEvents = events.stream(DoseMissedEvent.class)
                .filter(e -> e.medicationId().toString().equals(medId) && e.scheduledAt().equals(Instant.parse(scheduledAt1)))
                .count();
        assertThat(missedEvents).isEqualTo(1);

        // Re-authenticate after clock jump past 15-minute JWT TTL
        MvcResult cgLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "sched.editor@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String freshCgToken = objectMapper.readTree(cgLogin.getResponse().getContentAsString()).get("accessToken").asText();
        MvcResult srLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "+212661000001", "secret", "1234"))))
                .andExpect(status().isOk())
                .andReturn();
        String freshSeniorToken = objectMapper.readTree(srLogin.getResponse().getContentAsString()).get("accessToken").asText();

        // Encrypted Appointment CRUD + /sync delta pull
        Instant apptTime = timeProvider.now().plus(Duration.ofDays(2));
        MvcResult apptRes = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/appointments")
                        .header("Authorization", "Bearer " + freshCgToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "scheduledAt", apptTime.toString(),
                                "location", "CHU Ibn Rochd Casablanca",
                                "motif", "Controle cardiologie annuel"
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String apptId = objectMapper.readTree(apptRes.getResponse().getContentAsString()).get("id").asText();
        String rawMotif = jdbcTemplate.queryForObject(
                "SELECT motif_enc FROM appointments WHERE id = ?", String.class, UUID.fromString(apptId));
        assertThat(rawMotif).startsWith("v1:").doesNotContain("cardiologie");

        mockMvc.perform(put("/api/v1/appointments/" + apptId)
                        .header("Authorization", "Bearer " + freshSeniorToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "HONORE"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("HONORE"));

        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/sync")
                        .header("Authorization", "Bearer " + freshSeniorToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.medications[0].name").value("Simvastatine Secret"))
                .andExpect(jsonPath("$.appointments[0].status").value("HONORE"));

        // Soft-deactivate preserves dose history
        mockMvc.perform(delete("/api/v1/medications/" + medId)
                        .header("Authorization", "Bearer " + freshSeniorToken))
                .andExpect(status().isNoContent());
    }

    @Test
    void materializesRamadan2027SlotsKeepingExactLocalWallClockHour() throws Exception {
        Actor senior = registerSenior("+212661000099");
        // Verify materialization across Feb 2027 -> Mar 2027 Ramadan UTC+1 <-> UTC+0 transition
        LocalDate ramadanStart = LocalDate.of(2027, 2, 1);
        MvcResult medRes = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Amlodipine",
                                "formIconKey", "PILL_OVAL",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00"),
                                "startDate", ramadanStart.toString(),
                                "endDate", ramadanStart.plusDays(40).toString()
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String medId = objectMapper.readTree(medRes.getResponse().getContentAsString()).get("id").asText();
        int created = scheduleFacade.materializeWindow(UUID.fromString(medId), ramadanStart, 40);
        assertThat(created).isGreaterThanOrEqualTo(30);

        List<java.sql.Timestamp> rows = jdbcTemplate.queryForList(
                "SELECT scheduled_at FROM dose_events WHERE medication_id = ? ORDER BY scheduled_at ASC",
                java.sql.Timestamp.class,
                UUID.fromString(medId)
        );
        assertThat(rows).isNotEmpty();
        for (java.sql.Timestamp ts : rows) {
            ZonedDateTime local = ts.toInstant().atZone(CASABLANCA);
            assertThat(local.toLocalTime()).isEqualTo(LocalTime.of(8, 0));
        }
    }
}
