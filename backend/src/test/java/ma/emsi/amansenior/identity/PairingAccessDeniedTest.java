package ma.emsi.amansenior.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class PairingAccessDeniedTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private VerificationCodeSink verificationCodeSink;

    private String seniorToken(String phone) throws Exception {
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
        return objectMapper.readTree(r.getResponse().getContentAsString()).get("accessToken").asText();
    }

    private String caregiverToken(String email) throws Exception {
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
        return objectMapper.readTree(login.getResponse().getContentAsString()).get("accessToken").asText();
    }

    @Test
    void unauthenticatedRequestsFail401AndCaregiverCannotConfirmOrEditPermissions() throws Exception {
        mockMvc.perform(post("/api/v1/invitations")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/links")).andExpect(status().isUnauthorized());

        String sTok = seniorToken("+212653000001");
        String cgTok = caregiverToken("deniedcg@amansenior.ma");
        String otherSeniorTok = seniorToken("+212653000002");

        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + sTok))
                .andExpect(status().isCreated())
                .andReturn();
        String code = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();

        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + cgTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", code))))
                .andExpect(status().isOk())
                .andReturn();
        String linkId = objectMapper.readTree(acc.getResponse().getContentAsString()).get("id").asText();

        // Caregiver cannot confirm their own link (403)
        mockMvc.perform(post("/api/v1/links/" + linkId + "/confirm")
                        .header("Authorization", "Bearer " + cgTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("accept", true))))
                .andExpect(status().isForbidden());

        // Caregiver cannot edit permissions (403)
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + cgTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("canViewMedications", true))))
                .andExpect(status().isForbidden());

        // Unrelated senior cannot revoke someone else's link (IDOR -> 403)
        mockMvc.perform(delete("/api/v1/links/" + linkId)
                        .header("Authorization", "Bearer " + otherSeniorTok))
                .andExpect(status().isForbidden());
    }
}
