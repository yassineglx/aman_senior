package ma.emsi.amansenior.assistance;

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

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AssistanceAccessDeniedTest {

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
    void enforces401403AdminIdorAndSeniorOnlySos() throws Exception {
        Actor senior = registerSenior("+212682000001");
        Actor cg = registerCaregiver("ast.denied@amansenior.ma");
        Actor admin = registerCaregiver("ast.admin@amansenior.ma");
        jdbcTemplate.update("UPDATE users SET role = 'ADMIN' WHERE id = ?", admin.id());
        MvcResult adminLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "ast.admin@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String adminTok = objectMapper.readTree(adminLogin.getResponse().getContentAsString()).get("accessToken").asText();

        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/contacts")).andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/sos")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/contacts")
                        .header("Authorization", "Bearer " + adminTok))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/contacts")
                        .header("Authorization", "Bearer " + cg.token()))
                .andExpect(status().isForbidden());
        mockMvc.perform(post("/api/v1/sos")
                        .header("Authorization", "Bearer " + cg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isForbidden());

        MvcResult sos = mockMvc.perform(post("/api/v1/sos")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isCreated())
                .andReturn();
        String reqId = objectMapper.readTree(sos.getResponse().getContentAsString()).get("id").asText();
        mockMvc.perform(put("/api/v1/assistance-requests/" + reqId + "/status")
                        .header("Authorization", "Bearer " + cg.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "ACCEPTEE"))))
                .andExpect(status().isForbidden());
    }
}
