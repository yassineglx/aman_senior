package ma.emsi.amansenior.platform;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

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
class AdminBlindnessAndStatsTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private VerificationCodeSink verificationCodeSink;

    private record Actor(UUID id, String token) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior Stats",
                                "phone", phone,
                                "pin", "1234",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    private Actor registerCaregiver(String email) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Cg Stats",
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
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    @Test
    void statsRespectPermissionsAndAdminConsoleMasksIdentifiersAndBlocksUsers() throws Exception {
        Actor senior = registerSenior("+212703000001");
        Actor cgPartial = registerCaregiver("be08.partial@amansenior.ma");
        Actor cgToBlock = registerCaregiver("be08.blocked@amansenior.ma");
        Actor adminRaw = registerCaregiver("be08.admin@amansenior.ma");
        jdbcTemplate.update("UPDATE users SET role = 'ADMIN' WHERE id = ?", adminRaw.id());
        MvcResult adminLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "be08.admin@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String adminToken = objectMapper.readTree(adminLogin.getResponse().getContentAsString()).get("accessToken").asText();

        // Senior records a medication + mood check-in.
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "HiddenStatMed",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00"),
                                "startDate", LocalDate.now().toString()
                        ))))
                .andExpect(status().isCreated());
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "confirmedAtUtc", Instant.now().toString(),
                                "mood", "GOOD",
                                "source", "BUTTON"
                        ))))
                .andExpect(status().isOk());

        // Link partial caregiver (checkins ONLY, medications FALSE).
        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String code = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + cgPartial.token())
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
                                "canViewMedications", false,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", false,
                                "receivesMissedDoseAlerts", false,
                                "receivesHelpRequests", false,
                                "escalationRank", 1
                        ))))
                .andExpect(status().isOk());

        // Partial caregiver receives checkinRegularity ONLY, medicationAdherence key OMITTED!
        MvcResult statsRes = mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/stats?days=7")
                        .header("Authorization", "Bearer " + cgPartial.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.checkinRegularity.confirmedDays").value(1))
                .andReturn();
        assertThat(objectMapper.readTree(statsRes.getResponse().getContentAsString()).has("medicationAdherence")).isFalse();

        // Admin system-health, masked users, status block, and audit-logs!
        mockMvc.perform(get("/api/v1/admin/system-health")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.privacyBlind").value(true));

        MvcResult usersRes = mockMvc.perform(get("/api/v1/admin/users?q=amansenior.ma")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(usersRes.getResponse().getContentAsString()).contains("***@amansenior.ma");
        assertThat(usersRes.getResponse().getContentAsString()).doesNotContain("be08.partial@amansenior.ma");

        mockMvc.perform(put("/api/v1/admin/users/" + cgToBlock.id() + "/status")
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "BLOCKED", "reason", "Abuse test"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("BLOCKED"));

        mockMvc.perform(get("/api/v1/admin/audit-logs?action=ADMIN_ACCOUNT_STATUS_BLOCKED")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].action").value("ADMIN_ACCOUNT_STATUS_BLOCKED"));
    }
}
