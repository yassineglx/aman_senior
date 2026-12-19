package ma.emsi.amansenior.schedule;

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

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ScheduleAccessDeniedTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private VerificationCodeSink verificationCodeSink;

    private record Actor(UUID id, String token) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior",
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
                                "fullName", "Proche",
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
    void enforces401Unauth403Admin403Idor403MissingFlagAnd403RevokedLink() throws Exception {
        Actor senior = registerSenior("+212662000001");
        Actor unlinkedCg = registerCaregiver("sched.unlinked@amansenior.ma");
        Actor limitedCg = registerCaregiver("sched.limited@amansenior.ma");
        Actor admin = registerCaregiver("sched.admin@amansenior.ma");
        jdbcTemplate.update("UPDATE users SET role = 'ADMIN' WHERE id = ?", admin.id());
        MvcResult adminLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "sched.admin@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String adminToken = objectMapper.readTree(adminLogin.getResponse().getContentAsString()).get("accessToken").asText();

        // 401 unauthenticated
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/appointments")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/sync")).andExpect(status().isUnauthorized());

        // 403 ADMIN blindness
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/doses")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isForbidden());

        // 403 unlinked IDOR
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + unlinkedCg.token()))
                .andExpect(status().isForbidden());

        // Link limitedCg with checkins ONLY (meds=false, edit=false)
        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String code = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + limitedCg.token())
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

        // 403 missing permission flag
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + limitedCg.token()))
                .andExpect(status().isForbidden());
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + limitedCg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Blocked Med",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00"),
                                "startDate", LocalDate.now().toString()
                        ))))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/appointments")
                        .header("Authorization", "Bearer " + limitedCg.token()))
                .andExpect(status().isForbidden());

        // Grant meds view, verify 200, then revoke link -> immediate 403!
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "canViewCheckins", true,
                                "canViewMedications", true,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", false,
                                "receivesMissedDoseAlerts", false,
                                "receivesHelpRequests", false,
                                "escalationRank", 1
                        ))))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + limitedCg.token()))
                .andExpect(status().isOk());

        mockMvc.perform(delete("/api/v1/links/" + linkId)
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isNoContent());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + limitedCg.token()))
                .andExpect(status().isForbidden());
    }
}
