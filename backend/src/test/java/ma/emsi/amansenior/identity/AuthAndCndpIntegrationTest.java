package ma.emsi.amansenior.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.shared.MutableTimeProvider;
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
class AuthAndCndpIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Autowired
    private MutableTimeProvider timeProvider;

    @Autowired
    private VerificationCodeSink verificationCodeSink;

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    @Test
    void seniorRegistersAndLogsInWithArabicIndicDigitsThenAcceptsDisclaimer() throws Exception {
        MvcResult regResult = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Hajj Ahmed Bennani",
                                "phone", "+٢١٢٦١٠٠٠٠٠٠١",
                                "pin", "١٢٣٤",
                                "birthYear", 1948,
                                "preferredLocale", "ar_MA",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.refreshToken").isNotEmpty())
                .andExpect(jsonPath("$.user.role").value("SENIOR"))
                .andExpect(jsonPath("$.user.phone").value("+212610000001"))
                .andExpect(jsonPath("$.user.disclaimerAccepted").value(false))
                .andReturn();

        JsonNode regJson = objectMapper.readTree(regResult.getResponse().getContentAsString());
        String accessToken = regJson.get("accessToken").asText();

        // Confirm Argon2id hash (never plaintext PIN) stored in DB
        String storedHash = jdbcTemplate.queryForObject(
                "SELECT secret_hash FROM users WHERE phone = ?",
                String.class,
                "+212610000001"
        );
        assertThat(storedHash).startsWith("$argon2id$").doesNotContain("1234");

        // Login with Arabic-Indic digits matches ASCII PIN
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", "+212610000001",
                                "secret", "١٢٣٤"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.user.fullName").value("Hajj Ahmed Bennani"));

        // Accept legal disclaimer (Section 3.4) & update fontScale + theme
        mockMvc.perform(post("/api/v1/users/me/accept-disclaimer")
                        .header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.disclaimerAccepted").value(true));

        mockMvc.perform(put("/api/v1/users/me")
                        .header("Authorization", "Bearer " + accessToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fontScale", 1.5,
                                "themeMode", "HIGH_CONTRAST",
                                "preferredLocale", "ar"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.fontScale").value(1.5))
                .andExpect(jsonPath("$.themeMode").value("HIGH_CONTRAST"))
                .andExpect(jsonPath("$.preferredLocale").value("ar"));
    }

    @Test
    void caregiverRegistersVerifiesEmailAndLocksOutAfterFiveFailedAttempts() throws Exception {
        String email = "youssef.lockout@amansenior.ma";
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Youssef Bennani",
                                "email", email,
                                "password", "SecurePass123!",
                                "relationshipLabel", "Fils",
                                "preferredLocale", "fr",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.verificationRequired").value(true));

        // Login before email verification returns 403
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "secret", "SecurePass123!"
                        ))))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.errorCode").value("EMAIL_NOT_VERIFIED"));

        // Verify email using captured 6-digit code
        String code = verificationCodeSink.getLastCodeFor(email).orElseThrow();
        mockMvc.perform(post("/api/v1/auth/verify-email")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "email", email,
                                "code", code
                        ))))
                .andExpect(status().isOk());

        // 5 consecutive failed logins trigger HTTP 423 Locked (+1m)
        for (int i = 0; i < 4; i++) {
            mockMvc.perform(post("/api/v1/auth/login")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "identifier", email,
                                    "secret", "WrongPass!"
                            ))))
                    .andExpect(status().isUnauthorized());
        }
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "secret", "WrongPass!"
                        ))))
                .andExpect(status().isLocked())
                .andExpect(jsonPath("$.errorCode").value("AUTH_LOCKED"))
                .andExpect(jsonPath("$.retryAfterSeconds").isNumber());

        // Even correct password is blocked while locked
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "secret", "SecurePass123!"
                        ))))
                .andExpect(status().isLocked());

        // Advancing clock past 1 minute unlocks login
        timeProvider.advanceBy(Duration.ofSeconds(65));
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "secret", "SecurePass123!"
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken").isNotEmpty());
    }

    @Test
    void refreshTokenRotationRevokesEntireFamilyOnReplay() throws Exception {
        MvcResult reg = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Lalla Fatima Alaoui",
                                "phone", "+212620000002",
                                "pin", "5678",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String refresh1 = objectMapper.readTree(reg.getResponse().getContentAsString()).get("refreshToken").asText();

        // First rotation succeeds -> yields refresh2
        MvcResult rot = mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", refresh1))))
                .andExpect(status().isOk())
                .andReturn();
        String refresh2 = objectMapper.readTree(rot.getResponse().getContentAsString()).get("refreshToken").asText();
        assertThat(refresh2).isNotEqualTo(refresh1);

        // Replaying old refresh1 fails 401 AND revokes refresh2's entire token family!
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", refresh1))))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.errorCode").value("TOKEN_REUSE_DETECTED"));

        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", refresh2))))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void cndpExportReturnsDataAndAccountDeletionAnonymizesPiiAndInvalidatesJwt() throws Exception {
        MvcResult reg = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Sidi Mohamed Test",
                                "phone", "+212630000003",
                                "pin", "9988",
                                "birthYear", 1950,
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode json = objectMapper.readTree(reg.getResponse().getContentAsString());
        String accessToken = json.get("accessToken").asText();
        String userId = json.get("user").get("id").asText();

        // CNDP Export
        mockMvc.perform(get("/api/v1/users/me/export")
                        .header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.lawReference").value("CNDP 09-08"))
                .andExpect(jsonPath("$.profile.fullName").value("Sidi Mohamed Test"));

        // Account erasure/anonymization requires confirmation secret
        mockMvc.perform(delete("/api/v1/users/me")
                        .header("Authorization", "Bearer " + accessToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("confirmationSecret", "9988"))))
                .andExpect(status().isNoContent());

        // PII scrubbed in DB
        Map<String, Object> row = jdbcTemplate.queryForMap(
                "SELECT full_name, phone, email, status FROM users WHERE id = ?",
                java.util.UUID.fromString(userId)
        );
        assertThat(row.get("status")).isEqualTo("ANONYMIZED");
        assertThat(row.get("full_name")).isEqualTo("Utilisateur supprimé");
        assertThat(row.get("phone")).isNull();

        // Unexpired JWT is immediately rejected after deletion!
        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isUnauthorized());
    }
}
