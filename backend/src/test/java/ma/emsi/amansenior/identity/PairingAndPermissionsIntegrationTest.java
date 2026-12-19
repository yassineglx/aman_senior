package ma.emsi.amansenior.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.MutableTimeProvider;
import ma.emsi.amansenior.shared.Role;
import org.junit.jupiter.api.BeforeEach;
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
class PairingAndPermissionsIntegrationTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private MutableTimeProvider timeProvider;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private IdentityFacade identityFacade;

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    private record ActorAuth(UUID id, String token) {}

    private ActorAuth registerSenior(String phone, String pin) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior " + phone,
                                "phone", phone,
                                "pin", pin,
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new ActorAuth(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    private ActorAuth registerCaregiver(String email) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Proche " + email,
                                "email", email,
                                "password", "StrongPass123!",
                                "relationshipLabel", "Fils",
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
        return new ActorAuth(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    @Test
    void seniorInviteMutualConfirmPermissionsAllOffAndAutoDisableMissedDoseAndAudit() throws Exception {
        ActorAuth senior = registerSenior("+212651000001", "1234");
        ActorAuth caregiver = registerCaregiver("pair1@amansenior.ma");

        // Senior generates 8-char invite
        MvcResult invRes = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.code").isNotEmpty())
                .andExpect(jsonPath("$.qrPayload").isNotEmpty())
                .andReturn();
        String code = objectMapper.readTree(invRes.getResponse().getContentAsString()).get("code").asText();

        // Caregiver accepts -> EN_ATTENTE with all 7 booleans FALSE
        MvcResult accRes = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiver.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", code))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("EN_ATTENTE"))
                .andExpect(jsonPath("$.permissions.canViewMedications").value(false))
                .andExpect(jsonPath("$.permissions.receivesMissedDoseAlerts").value(false))
                .andReturn();
        String linkId = objectMapper.readTree(accRes.getResponse().getContentAsString()).get("id").asText();

        // Reusing code returns 410 Gone
        mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiver.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", code))))
                .andExpect(status().isGone());

        // Senior confirms -> ACTIF
        mockMvc.perform(post("/api/v1/links/" + linkId + "/confirm")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("accept", true))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACTIF"));

        // Setting receivesMissedDoseAlerts=true while canViewMedications=false auto-forces receivesMissedDoseAlerts=false (RG-1)!
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "canViewCheckins", true,
                                "canViewMedications", false,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", true,
                                "receivesMissedDoseAlerts", true,
                                "receivesHelpRequests", true,
                                "escalationRank", 2
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.permissions.canViewCheckins").value(true))
                .andExpect(jsonPath("$.permissions.receivesMissedDoseAlerts").value(false))
                .andExpect(jsonPath("$.permissions.escalationRank").value(2));

        // Enabling both works and grants access via IdentityFacade
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "canViewCheckins", true,
                                "canViewMedications", true,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", true,
                                "receivesMissedDoseAlerts", true,
                                "receivesHelpRequests", true,
                                "escalationRank", 1
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.permissions.receivesMissedDoseAlerts").value(true));

        identityFacade.assertAccess(caregiver.id(), Role.PROCHE, senior.id(), CarePermission.CAN_VIEW_MEDICATIONS);
        assertThat(identityFacade.getRankedAlertRecipientIds(senior.id(), CarePermission.RECEIVES_MISSED_DOSE_ALERTS))
                .containsExactly(caregiver.id());

        // Instant revocation removes access & writes audit_logs row (RF-6.2, RG-6)
        mockMvc.perform(delete("/api/v1/links/" + linkId)
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isNoContent());

        assertThat(identityFacade.getGrantedPermissions(caregiver.id(), senior.id())).isEmpty();
        Integer auditCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM audit_logs WHERE senior_id = ? AND action IN ('CARE_LINK_PERMISSIONS_UPDATED', 'CARE_LINK_REVOKED')",
                Integer.class,
                senior.id()
        );
        assertThat(auditCount).isGreaterThanOrEqualTo(2);
    }

    @Test
    void caregiverQrOnboardingAndMaxFiveActiveLinksAndExpiry() throws Exception {
        ActorAuth senior = registerSenior("+212652000001", "1111");
        // 5 active caregivers succeed, 6th returns 409 Conflict (RG-2)
        for (int i = 1; i <= 6; i++) {
            ActorAuth cg = registerCaregiver("max" + i + "@amansenior.ma");
            MvcResult invRes = mockMvc.perform(post("/api/v1/invitations")
                            .header("Authorization", "Bearer " + senior.token()))
                    .andExpect(status().isCreated())
                    .andReturn();
            String code = objectMapper.readTree(invRes.getResponse().getContentAsString()).get("code").asText();
            MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                            .header("Authorization", "Bearer " + cg.token())
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("code", code))))
                    .andExpect(status().isOk())
                    .andReturn();
            String linkId = objectMapper.readTree(acc.getResponse().getContentAsString()).get("id").asText();
            mockMvc.perform(post("/api/v1/links/" + linkId + "/confirm")
                            .header("Authorization", "Bearer " + senior.token())
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("accept", true))))
                    .andExpect(i <= 5 ? status().isOk() : status().isConflict());
        }

        // Caregiver creates pre-filled QR onboarding invite
        ActorAuth inviter = registerCaregiver("onboarder@amansenior.ma");
        MvcResult qrInv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + inviter.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "prefillSenior", Map.of(
                                        "fullName", "Oncle Hassan",
                                        "phone", "+212659999999",
                                        "birthYear", 1945,
                                        "preferredLocale", "ar_MA"
                                )
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String qrCode = objectMapper.readTree(qrInv.getResponse().getContentAsString()).get("code").asText();

        mockMvc.perform(get("/api/v1/invitations/preview").param("code", qrCode))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.prefillSenior.fullName").value("Oncle Hassan"));

        mockMvc.perform(post("/api/v1/auth/onboard-via-qr")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "code", qrCode,
                                "fullName", "Oncle Hassan",
                                "phone", "+212659999999",
                                "preferredLocale", "ar_MA",
                                "pin", "٤٣٢١",
                                "cndpConsentAccepted", true,
                                "disclaimerAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.role").value("SENIOR"));

        // Expired invite (>24h) fails 410 Gone (re-authenticate after +25h since 15m JWT also expires!)
        MvcResult expInv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String expCode = objectMapper.readTree(expInv.getResponse().getContentAsString()).get("code").asText();
        timeProvider.advanceBy(Duration.ofHours(25));
        mockMvc.perform(get("/api/v1/invitations/preview").param("code", expCode))
                .andExpect(status().isGone());
        MvcResult freshLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "onboarder@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk())
                .andReturn();
        String freshInviterToken = objectMapper.readTree(freshLogin.getResponse().getContentAsString()).get("accessToken").asText();
        mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + freshInviterToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", expCode))))
                .andExpect(status().isGone());
    }
}
