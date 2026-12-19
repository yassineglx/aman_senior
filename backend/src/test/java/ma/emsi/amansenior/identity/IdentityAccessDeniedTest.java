package ma.emsi.amansenior.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class IdentityAccessDeniedTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private IdentityFacade identityFacade;

    @Test
    void unauthenticatedRequestsReceive401OnAllProtectedEndpoints() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")).andExpect(status().isUnauthorized());
        mockMvc.perform(put("/api/v1/users/me").contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/users/me/accept-disclaimer")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/users/me/export")).andExpect(status().isUnauthorized());
        mockMvc.perform(delete("/api/v1/users/me").contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/auth/logout").contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsAdminBlindnessUnlinkedIdorAndInvalidSecret() throws Exception {
        MvcResult reg = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior Access Check",
                                "phone", "+212640000004",
                                "pin", "2468",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode json = objectMapper.readTree(reg.getResponse().getContentAsString());
        UUID seniorId = UUID.fromString(json.get("user").get("id").asText());
        String accessToken = json.get("accessToken").asText();

        UUID adminId = UUID.randomUUID();
        UUID unlinkedCaregiverId = UUID.randomUUID();

        // 403 ADMIN blindness (RF-6.1)
        assertThatThrownBy(() -> identityFacade.assertAccess(
                adminId, Role.ADMIN, seniorId, CarePermission.CAN_VIEW_MEDICATIONS))
                .isInstanceOf(DomainException.class)
                .satisfies(ex -> assertThat(((DomainException) ex).getStatus().value()).isEqualTo(403));

        // 403 Unlinked caregiver IDOR (RG-1)
        assertThatThrownBy(() -> identityFacade.assertAccess(
                unlinkedCaregiverId, Role.PROCHE, seniorId, CarePermission.CAN_VIEW_CHECKINS))
                .isInstanceOf(DomainException.class)
                .satisfies(ex -> assertThat(((DomainException) ex).getStatus().value()).isEqualTo(403));

        // Self access allowed for SENIOR
        identityFacade.assertAccess(seniorId, Role.SENIOR, seniorId, CarePermission.CAN_VIEW_MEDICATIONS);

        // Wrong confirmation secret rejects account deletion (403)
        mockMvc.perform(delete("/api/v1/users/me")
                        .header("Authorization", "Bearer " + accessToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("confirmationSecret", "0000"))))
                .andExpect(status().isForbidden());

        // Registration without CNDP consent fails (400)
        mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "No Consent",
                                "phone", "+212640000099",
                                "pin", "1111",
                                "cndpConsentAccepted", false
                        ))))
                .andExpect(status().isBadRequest());
    }
}
