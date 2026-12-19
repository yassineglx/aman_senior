package ma.emsi.amansenior.wellbeing;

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

import java.util.Map;
import java.util.UUID;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class WellbeingAccessDeniedTest {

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
    void enforces401403AdminIdorAndSeniorOnlyCheckin() throws Exception {
        Actor senior = registerSenior("+212672000001");
        Actor cg = registerCaregiver("wb.denied@amansenior.ma");
        Actor admin = registerCaregiver("wb.admin@amansenior.ma");
        jdbcTemplate.update("UPDATE users SET role = 'ADMIN' WHERE id = ?", admin.id());
        MvcResult adminLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "wb.admin@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String adminTok = objectMapper.readTree(adminLogin.getResponse().getContentAsString()).get("accessToken").asText();

        // 401 unauthenticated
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/checkins")).andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")).andExpect(status().isUnauthorized());
        mockMvc.perform(delete("/api/v1/seniors/" + senior.id() + "/checkins/today")).andExpect(status().isUnauthorized());

        // 403 ADMIN blindness
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + adminTok))
                .andExpect(status().isForbidden());

        // 403 unlinked IDOR
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + cg.token()))
                .andExpect(status().isForbidden());
        // Caregiver cannot submit check-in on behalf of Senior (403)
        mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/checkins")
                        .header("Authorization", "Bearer " + cg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isForbidden());
    }
}
