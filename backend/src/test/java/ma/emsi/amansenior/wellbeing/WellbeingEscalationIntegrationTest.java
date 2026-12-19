package ma.emsi.amansenior.wellbeing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import ma.emsi.amansenior.shared.LocalScheduleClock;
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
class WellbeingEscalationIntegrationTest {

    private static final ZoneId CASABLANCA = ZoneId.of("Africa/Casablanca");

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private MutableTimeProvider timeProvider;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private WellbeingFacade wellbeingFacade;
    @Autowired private ApplicationEvents events;

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    private record Actor(UUID id, String token, String linkId) {}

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
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText(), null);
    }

    private Actor linkCaregiver(Actor senior, String email, int rank) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "CG " + rank,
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
        UUID cgId = UUID.fromString(lj.get("user").get("id").asText());
        String cgTok = lj.get("accessToken").asText();

        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String invCode = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + cgTok)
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
                                "canViewCheckins", true,
                                "canViewMedications", false,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", true,
                                "receivesMissedDoseAlerts", false,
                                "receivesHelpRequests", false,
                                "escalationRank", rank
                        ))))
                .andExpect(status().isOk());
        return new Actor(cgId, cgTok, linkId);
    }

    private String freshToken(String identifier, String secret) throws Exception {
        MvcResult login = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", identifier, "secret", secret))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(login.getResponse().getContentAsString()).get("accessToken").asText();
    }

    private void jumpTo(Instant target) {
        timeProvider.advanceBy(Duration.between(timeProvider.now(), target));
    }

    @Test
    void oneTapCheckinSupportsUndoWithin60sAndRejectsUndoAfter60s() throws Exception {
        Actor senior = registerSenior("+212671000001");

        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("source", "BUTTON"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.undoAllowedSeconds").value(60));

        // Undo inside 10s succeeds (204)
        mockMvc.perform(delete("/api/v1/seniors/" + senior.id() + "/checkins/today")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isNoContent());

        // Re-tap, advance +65s -> undo rejected (409 UNDO_WINDOW_EXPIRED)
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("source", "BUTTON"))))
                .andExpect(status().isOk());

        timeProvider.advanceBy(Duration.ofSeconds(65));
        mockMvc.perform(delete("/api/v1/seniors/" + senior.id() + "/checkins/today")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.errorCode").value("UNDO_WINDOW_EXPIRED"));
    }

    @Test
    void escalatesAcrossRanksHaltsOnAckSkipsRevokedRankAndAutoResolvesOnLateCheckin() throws Exception {
        Actor senior = registerSenior("+212671000002");
        Actor rank1 = linkCaregiver(senior, "wb.r1@amansenior.ma", 1);
        Actor rank2 = linkCaregiver(senior, "wb.r2@amansenior.ma", 2);
        Actor rank3 = linkCaregiver(senior, "wb.r3@amansenior.ma", 3);

        // Set deadline to 11:00, grace 30m, step 20m
        LocalDate targetDay = timeProvider.todayIn(CASABLANCA).plusDays(1);
        Instant deadlinePlus31 = LocalScheduleClock.resolveDailySlot(targetDay, LocalTime.of(11, 31), CASABLANCA);

        // Revoke Rank-2 mid-flight before escalation hits Level 2 (Review Focus #2)
        mockMvc.perform(delete("/api/v1/links/" + rank2.linkId())
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isNoContent());

        jumpTo(deadlinePlus31);
        wellbeingFacade.runEscalationEvaluationTick();
        // Calling twice in same window creates strictly ONE daily absence chain (RG-4)
        wellbeingFacade.runEscalationEvaluationTick();

        Integer count = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM alert_cases WHERE senior_id = ? AND alert_type = 'ABSENCE'",
                Integer.class, senior.id());
        assertThat(count).isEqualTo(1);

        EscalationStepTriggeredEvent lvl1 = events.stream(EscalationStepTriggeredEvent.class)
                .filter(e -> e.seniorId().equals(senior.id()) && e.escalationLevel() == 1)
                .findFirst().orElseThrow();
        assertThat(lvl1.recipientUserIds()).containsExactly(rank1.id());

        // +21 minutes -> Level 2 skips revoked rank2 and notifies rank3!
        timeProvider.advanceBy(Duration.ofMinutes(21));
        wellbeingFacade.runEscalationEvaluationTick();

        EscalationStepTriggeredEvent lvl2 = events.stream(EscalationStepTriggeredEvent.class)
                .filter(e -> e.seniorId().equals(senior.id()) && e.escalationLevel() == 2)
                .findFirst().orElseThrow();
        assertThat(lvl2.recipientUserIds()).doesNotContain(rank2.id()).contains(rank3.id());

        // Caregiver acknowledges ("Je l'appelle") -> halts escalation (RG-4)
        String r1Fresh = freshToken("wb.r1@amansenior.ma", "StrongPass123!");
        mockMvc.perform(post("/api/v1/alerts/" + lvl1.alertCaseId() + "/acknowledge")
                        .header("Authorization", "Bearer " + r1Fresh))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACKNOWLEDGED"));

        timeProvider.advanceBy(Duration.ofMinutes(30));
        wellbeingFacade.runEscalationEvaluationTick();
        long lvl3Count = events.stream(EscalationStepTriggeredEvent.class)
                .filter(e -> e.seniorId().equals(senior.id()) && e.escalationLevel() == 3)
                .count();
        assertThat(lvl3Count).isEqualTo(0);

        // Late offline check-in auto-resolves the alert!
        String seniorFresh = freshToken("+212671000002", "1234");
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + seniorFresh)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "localDate", targetDay.toString(),
                                "source", "OFFLINE_SYNC"
                        ))))
                .andExpect(status().isOk());

        String finalStatus = jdbcTemplate.queryForObject(
                "SELECT status FROM alert_cases WHERE id = ?", String.class, lvl1.alertCaseId());
        assertThat(finalStatus).isEqualTo("RESOLVED");
    }
}
