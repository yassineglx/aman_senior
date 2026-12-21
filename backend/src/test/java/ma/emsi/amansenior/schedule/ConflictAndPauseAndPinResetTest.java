package ma.emsi.amansenior.schedule;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import ma.emsi.amansenior.shared.MutableTimeProvider;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ConflictAndPauseAndPinResetTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private MutableTimeProvider timeProvider;

    private record Actor(UUID id, String token, String refreshToken) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Hajj Test",
                                "phone", phone,
                                "pin", "1234",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(
                UUID.fromString(j.get("user").get("id").asText()),
                j.get("accessToken").asText(),
                j.get("refreshToken").asText()
        );
    }

    private Actor registerCaregiver(String email) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Youssef Test",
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
        JsonNode j = objectMapper.readTree(login.getResponse().getContentAsString());
        return new Actor(
                UUID.fromString(j.get("user").get("id").asText()),
                j.get("accessToken").asText(),
                j.get("refreshToken").asText()
        );
    }

    private String linkAndGrantFull(Actor senior, Actor caregiver) throws Exception {
        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String code = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiver.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", code))))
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
                                "canViewCheckins", true,
                                "canViewMedications", true,
                                "canViewAppointments", true,
                                "canEditReminders", true,
                                "receivesAbsenceAlerts", true,
                                "receivesMissedDoseAlerts", true,
                                "receivesHelpRequests", true,
                                "escalationRank", 1
                        ))))
                .andExpect(status().isOk());
        return linkId;
    }

    @Test
    void caregiverApprovesPinResetRevokingPriorTokensAndNormalizingArabicDigits() throws Exception {
        Actor senior = registerSenior("+212701000001");
        Actor caregiver = registerCaregiver("be07.pin@amansenior.ma");
        linkAndGrantFull(senior, caregiver);

        MvcResult reqRes = mockMvc.perform(post("/api/v1/auth/pin-reset/request")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("phone", "+212701000001", "newPin", "٥٦٧٨"))))
                .andExpect(status().isAccepted())
                .andReturn();
        String requestId = objectMapper.readTree(reqRes.getResponse().getContentAsString()).get("requestId").asText();

        mockMvc.perform(get("/api/v1/auth/pin-reset/pending")
                        .header("Authorization", "Bearer " + caregiver.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].requestId").value(requestId));

        mockMvc.perform(post("/api/v1/auth/pin-reset/" + requestId + "/approve")
                        .header("Authorization", "Bearer " + caregiver.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.priorTokensRevoked").value(true));

        // Prior refresh token must be revoked!
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", senior.refreshToken()))))
                .andExpect(status().isUnauthorized());

        // Old PIN fails, new PIN succeeds.
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "+212701000001", "secret", "1234"))))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "+212701000001", "secret", "5678"))))
                .andExpect(status().isOk());
    }

    @Test
    void lwwConflictArchivesEncryptedRevisionAndClampsFutureClockSkewToPlus5Minutes() throws Exception {
        Actor senior = registerSenior("+212701000002");
        Actor caregiver = registerCaregiver("be07.lww@amansenior.ma");
        linkAndGrantFull(senior, caregiver);

        MvcResult created = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Amlodipine",
                                "dosageNote", "5 mg",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00"),
                                "startDate", LocalDate.now().toString()
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String medId = objectMapper.readTree(created.getResponse().getContentAsString()).get("id").asText();

        // Caregiver advances version 1 -> 2.
        mockMvc.perform(put("/api/v1/medications/" + medId)
                        .header("Authorization", "Bearer " + caregiver.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "dosageNote", "10 mg"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(2));

        // Offline phone sends stale expectedVersion=1 with a +2h future skewed clock!
        Instant serverNow = timeProvider.now();
        Instant futureSkewed = serverNow.plus(Duration.ofHours(2));
        mockMvc.perform(put("/api/v1/medications/" + medId)
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "dosageNote", "7.5 mg",
                                "expectedVersion", 1,
                                "clientUpdatedAt", futureSkewed.toString()
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.conflictDetected").value(true));

        MvcResult revs = mockMvc.perform(get("/api/v1/medications/" + medId + "/revisions")
                        .header("Authorization", "Bearer " + caregiver.token()))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode arr = objectMapper.readTree(revs.getResponse().getContentAsString());
        assertThat(arr).hasSize(1);
        Instant clamped = Instant.parse(arr.get(0).get("effectiveClientUpdatedAt").asText());
        assertThat(clamped).isBeforeOrEqualTo(serverNow.plus(Duration.ofMinutes(6)));

        // Verify snapshot_json_enc is encrypted at rest in DB (no plaintext "Amlodipine").
        String raw = jdbcTemplate.queryForObject(
                "SELECT snapshot_json_enc FROM entity_revisions WHERE entity_id = ?",
                String.class,
                UUID.fromString(medId)
        );
        assertThat(raw).isNotBlank().doesNotContain("Amlodipine");
    }

    @Test
    void pauseModeRejectsInvalidWindow() throws Exception {
        Actor senior = registerSenior("+212701000003");
        Instant now = timeProvider.now();
        mockMvc.perform(put("/api/v1/seniors/" + senior.id() + "/wellbeing-settings")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "seniorId", senior.id(),
                                "pauseStart", now.plus(Duration.ofDays(2)).toString(),
                                "pauseEnd", now.plus(Duration.ofDays(1)).toString(),
                                "pauseReason", "Invalid"
                        ))))
                .andExpect(status().isBadRequest());
    }

    @Test
    void updatingCheckinDeadlinePreservesActivePauseUntilClearPauseIsExplicit() throws Exception {
        Actor senior = registerSenior("+212701000004");
        Instant now = timeProvider.now();
        mockMvc.perform(put("/api/v1/seniors/" + senior.id() + "/wellbeing-settings")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "seniorId", senior.id(),
                                "pauseStart", now.toString(),
                                "pauseEnd", now.plus(Duration.ofDays(3)).toString(),
                                "pauseReason", "Voyage"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.pauseReason").value("Voyage"));

        // Updating only deadlineTime/graceMinutes must preserve the active pause!
        mockMvc.perform(put("/api/v1/seniors/" + senior.id() + "/wellbeing-settings")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "seniorId", senior.id(),
                                "deadlineTime", "10:30",
                                "graceMinutes", 45
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.deadlineTime").value("10:30:00"))
                .andExpect(jsonPath("$.pauseReason").value("Voyage"));

        // Explicit clearPause=true ends pause mode
        mockMvc.perform(put("/api/v1/seniors/" + senior.id() + "/wellbeing-settings")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "seniorId", senior.id(),
                                "clearPause", true
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.pauseEnd").doesNotExist());
    }

    @Test
    void clearingMedicationFieldsPersistsAndIntervalHoursMaterializesMultipleDailyDoses() throws Exception {
        Actor senior = registerSenior("+212701000005");
        LocalDate today = LocalDate.now();
        MvcResult created = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Antibiotique",
                                "dosageNote", "500 mg",
                                "optionalNote", "Avec repas",
                                "frequencyType", "INTERVAL_HOURS",
                                "intervalHours", 8,
                                "timesOfDay", List.of("08:00"),
                                "startDate", today.toString(),
                                "endDate", today.plusDays(5).toString()
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String medId = objectMapper.readTree(created.getResponse().getContentAsString()).get("id").asText();

        // INTERVAL_HOURS (every 8h from 08:00) should materialize >= 2 slots per day (>= 10 over 6 days)
        MvcResult dosesRes = mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/doses")
                        .param("from", today.toString())
                        .param("to", today.toString())
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode doses = objectMapper.readTree(dosesRes.getResponse().getContentAsString());
        assertThat(doses.size()).isGreaterThanOrEqualTo(2);

        // Clearing optionalNote, dosageNote, and endDate via PUT must persist null values
        mockMvc.perform(put("/api/v1/medications/" + medId)
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "dosageNote", "",
                                "optionalNote", "",
                                "frequencyType", "DAILY",
                                "clearEndDate", true
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.dosageNote").doesNotExist())
                .andExpect(jsonPath("$.optionalNote").doesNotExist())
                .andExpect(jsonPath("$.endDate").doesNotExist())
                .andExpect(jsonPath("$.intervalHours").doesNotExist());
    }
}
