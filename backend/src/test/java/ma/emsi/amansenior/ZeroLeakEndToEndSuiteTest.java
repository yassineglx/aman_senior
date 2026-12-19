package ma.emsi.amansenior;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import ma.emsi.amansenior.schedule.ScheduleFacade;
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

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * QA-01: Aggregated Cross-Module Zero-Leak Security Suite & Live OpenAPI 3.1 Contract Conformance.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ZeroLeakEndToEndSuiteTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private MutableTimeProvider timeProvider;
    @Autowired private ScheduleFacade scheduleFacade;

    private record Actor(UUID id, String accessToken, String refreshToken) {}

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    private Actor registerSenior(String phone, String pin) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Senior ZeroLeak",
                                "phone", phone,
                                "pin", pin,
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
                                "fullName", "Caregiver ZeroLeak",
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
        return login(email, "StrongPass123!");
    }

    private Actor login(String identifier, String secret) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", identifier, "secret", secret))))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(
                UUID.fromString(j.get("user").get("id").asText()),
                j.get("accessToken").asText(),
                j.get("refreshToken").asText()
        );
    }

    @Test
    void enforcesAllSevenMandatoryZeroLeakSecurityInvariantsAcrossAllModules() throws Exception {
        Actor senior1 = registerSenior("+212710000001", "1234");
        Actor senior2 = registerSenior("+212710000002", "5678");
        Actor caregiverA = registerCaregiver("qa01.cga@amansenior.ma");
        Actor caregiverFull = registerCaregiver("qa01.cgfull@amansenior.ma");
        Actor adminRaw = registerCaregiver("qa01.admin@amansenior.ma");
        jdbcTemplate.update("UPDATE users SET role = 'ADMIN' WHERE id = ?", adminRaw.id());
        Actor admin = login("qa01.admin@amansenior.ma", "StrongPass123!");

        // Senior 1 & Senior 2 create sensitive AES-256-GCM medications ("BisoprololSecret" & "WarfarineSecret")
        mockMvc.perform(post("/api/v1/seniors/" + senior1.id() + "/medications")
                        .header("Authorization", "Bearer " + senior1.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "BisoprololSecret",
                                "graceMinutes", 10,
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("00:05"),
                                "startDate", LocalDate.now().toString(),
                                "notifyCaregiversOnMissed", true
                        ))))
                .andExpect(status().isCreated());

        MvcResult s2MedRes = mockMvc.perform(post("/api/v1/seniors/" + senior2.id() + "/medications")
                        .header("Authorization", "Bearer " + senior2.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "WarfarineSecret",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("08:00"),
                                "startDate", LocalDate.now().toString()
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String s2MedId = objectMapper.readTree(s2MedRes.getResponse().getContentAsString()).get("id").asText();

        // Pair caregiverA with Senior 1 (can_view_checkins=true, can_view_medications=false)
        String linkA = pairAndConfirm(senior1, caregiverA);
        setPermissions(senior1.accessToken(), linkA, true, false, false, false, true, false, true, 2);

        // Pair caregiverFull with Senior 1 (full permissions)
        String linkFull = pairAndConfirm(senior1, caregiverFull);
        setPermissions(senior1.accessToken(), linkFull, true, true, true, true, true, true, true, 1);

        // (1) Cross-Senior IDOR: Caregiver A (linked to Senior 1) attempts GET/PUT/POST/DELETE on Senior 2 -> 403
        mockMvc.perform(get("/api/v1/seniors/" + senior2.id() + "/medications")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(post("/api/v1/seniors/" + senior2.id() + "/medications")
                        .header("Authorization", "Bearer " + caregiverA.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Injected\"}"))
                .andExpect(status().isForbidden());
        mockMvc.perform(put("/api/v1/medications/" + s2MedId)
                        .header("Authorization", "Bearer " + caregiverA.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"dosageNote\":\"Tampered\"}"))
                .andExpect(status().isForbidden());
        mockMvc.perform(delete("/api/v1/medications/" + s2MedId)
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/caregiver/seniors/" + senior2.id() + "/overview")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior2.id() + "/stats")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());

        // (2) Partial Permission Server-Side Omission (RF-5.4): Caregiver A sees ZERO medication data on Senior 1
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/medications")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/doses")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());

        MvcResult ovRes = mockMvc.perform(get("/api/v1/caregiver/seniors/" + senior1.id() + "/overview")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isOk())
                .andReturn();
        String ovBody = ovRes.getResponse().getContentAsString();
        JsonNode ovJson = objectMapper.readTree(ovBody);
        assertThat(ovJson.has("todayDosesSummary")).isFalse();
        assertThat(ovJson.has("upcomingMedications")).isFalse();
        assertThat(ovBody).doesNotContain("BisoprololSecret");

        MvcResult stRes = mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/stats?days=7")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(objectMapper.readTree(stRes.getResponse().getContentAsString()).has("medicationAdherence")).isFalse();

        // (3) Instant Link Revocation (RG-6): Unexpired 15m JWT fails immediately with 403 on next request
        mockMvc.perform(delete("/api/v1/links/" + linkA)
                        .header("Authorization", "Bearer " + senior1.accessToken()))
                .andExpect(status().isNoContent());
        mockMvc.perform(get("/api/v1/caregiver/seniors/" + senior1.id() + "/overview")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/checkins")
                        .header("Authorization", "Bearer " + caregiverA.accessToken()))
                .andExpect(status().isForbidden());

        // (4) Single-Use & 24h-Expiry Invitation Codes -> 410 Gone (RG-2)
        MvcResult usedInv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior1.accessToken()))
                .andExpect(status().isCreated())
                .andReturn();
        String singleUseCode = objectMapper.readTree(usedInv.getResponse().getContentAsString()).get("code").asText();
        mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiverA.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", singleUseCode))))
                .andExpect(status().isOk());
        mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiverA.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", singleUseCode))))
                .andExpect(status().isGone());

        MvcResult expInv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior2.accessToken()))
                .andExpect(status().isCreated())
                .andReturn();
        String expiringCode = objectMapper.readTree(expInv.getResponse().getContentAsString()).get("code").asText();
        timeProvider.advanceBy(Duration.ofHours(25));
        Actor caregiverAFresh = login("qa01.cga@amansenior.ma", "StrongPass123!");
        mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiverAFresh.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", expiringCode))))
                .andExpect(status().isGone());
        timeProvider.reset();

        // (5) Refresh Token Replay -> 401 Unauthorized + Full Token Family Revocation
        Actor seniorFresh = login("+212710000001", "1234");
        MvcResult rotated = mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", seniorFresh.refreshToken()))))
                .andExpect(status().isOk())
                .andReturn();
        String childRefresh = objectMapper.readTree(rotated.getResponse().getContentAsString()).get("refreshToken").asText();
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", seniorFresh.refreshToken()))))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", childRefresh))))
                .andExpect(status().isUnauthorized());

        // (6) ADMIN Personal-Data Blindness (RF-6.1): 403 on all personal/clinical/export endpoints
        Actor adminFresh = login("qa01.admin@amansenior.ma", "StrongPass123!");
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/medications")
                        .header("Authorization", "Bearer " + adminFresh.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/doses")
                        .header("Authorization", "Bearer " + adminFresh.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/seniors/" + senior1.id() + "/checkins")
                        .header("Authorization", "Bearer " + adminFresh.accessToken()))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/v1/users/me/export")
                        .header("Authorization", "Bearer " + adminFresh.accessToken()))
                .andExpect(status().isForbidden());

        // (7) Push & Fallback Privacy Masking (RG-5): Trigger missed dose + SOS, assert ZERO medication names in notifications/fallbacks
        Actor senior1Now = login("+212710000001", "1234");
        mockMvc.perform(post("/api/v1/sos")
                        .header("Authorization", "Bearer " + senior1Now.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"message\":\"Urgence test RG-5\"}"))
                .andExpect(status().isCreated());
        timeProvider.advanceBy(Duration.ofHours(25));
        scheduleFacade.runMissedDoseEvaluationTick();
        timeProvider.reset();

        List<String> pushPayloads = jdbcTemplate.queryForList(
                "SELECT CONCAT(safe_push_title, ' ', safe_push_body) FROM notifications",
                String.class
        );
        List<String> fallbackPayloads = jdbcTemplate.queryForList(
                "SELECT safe_body FROM outbound_fallback_messages",
                String.class
        );
        assertThat(pushPayloads).isNotEmpty();
        for (String text : pushPayloads) {
            assertThat(text).doesNotContainIgnoringCase("Bisoprolol").doesNotContainIgnoringCase("Warfarine");
        }
        for (String text : fallbackPayloads) {
            assertThat(text).doesNotContainIgnoringCase("Bisoprolol").doesNotContainIgnoringCase("Warfarine");
        }
    }

    @Test
    void liveSpringDocApiDocsConformsToEveryPathInAuthoritativeOpenApiYaml() throws Exception {
        MvcResult apiDocs = mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode livePathsNode = objectMapper.readTree(apiDocs.getResponse().getContentAsString()).get("paths");
        assertThat(livePathsNode).isNotNull();

        Set<String> liveNormalizedPaths = new HashSet<>();
        livePathsNode.fieldNames().forEachRemaining(p -> liveNormalizedPaths.add(normalizePathTemplate(p)));

        Path yamlPath = Path.of("..", "docs", "api", "openapi.yaml");
        assertThat(Files.exists(yamlPath)).isTrue();
        String yaml = Files.readString(yamlPath);
        Matcher m = Pattern.compile("^  (/api/v1/[^\\s:]+):", Pattern.MULTILINE).matcher(yaml);
        List<String> specPaths = new ArrayList<>();
        while (m.find()) {
            specPaths.add(m.group(1));
        }
        assertThat(specPaths).hasSizeGreaterThanOrEqualTo(45);

        List<String> missing = specPaths.stream()
                .filter(sp -> !liveNormalizedPaths.contains(normalizePathTemplate(sp)))
                .toList();
        assertThat(missing)
                .withFailMessage("Live /v3/api-docs is missing documented openapi.yaml paths: %s (found: %s)", missing, liveNormalizedPaths)
                .isEmpty();
    }

    private String normalizePathTemplate(String path) {
        return path.replaceAll("\\{[^/]+}", "{}");
    }

    private String pairAndConfirm(Actor senior, Actor caregiver) throws Exception {
        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.accessToken()))
                .andExpect(status().isCreated())
                .andReturn();
        String code = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + caregiver.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("code", code))))
                .andExpect(status().isOk())
                .andReturn();
        String linkId = objectMapper.readTree(acc.getResponse().getContentAsString()).get("id").asText();
        mockMvc.perform(post("/api/v1/links/" + linkId + "/confirm")
                        .header("Authorization", "Bearer " + senior.accessToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("accept", true))))
                .andExpect(status().isOk());
        return linkId;
    }

    private void setPermissions(
            String seniorToken,
            String linkId,
            boolean checkins,
            boolean meds,
            boolean appts,
            boolean edit,
            boolean absence,
            boolean missedDose,
            boolean help,
            int rank
    ) throws Exception {
        mockMvc.perform(put("/api/v1/links/" + linkId + "/permissions")
                        .header("Authorization", "Bearer " + seniorToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "canViewCheckins", checkins,
                                "canViewMedications", meds,
                                "canViewAppointments", appts,
                                "canEditReminders", edit,
                                "receivesAbsenceAlerts", absence,
                                "receivesMissedDoseAlerts", missedDose,
                                "receivesHelpRequests", help,
                                "escalationRank", rank
                        ))))
                .andExpect(status().isOk());
    }
}
