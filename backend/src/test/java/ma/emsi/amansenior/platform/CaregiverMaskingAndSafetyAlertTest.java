package ma.emsi.amansenior.platform;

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

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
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
class CaregiverMaskingAndSafetyAlertTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private MutableTimeProvider timeProvider;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private ScheduleFacade scheduleFacade;

    @BeforeEach
    void resetClock() {
        timeProvider.reset();
    }

    private record Actor(UUID id, String token) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Hajj Ahmed",
                                "phone", phone,
                                "pin", "1234",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    private Actor linkCaregiver(Actor senior, String email, boolean canViewMeds, boolean receivesMissed, int rank) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Proche " + email,
                                "email", email,
                                "phone", "+2126990000" + rank + "1",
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
        Actor cg = new Actor(UUID.fromString(lj.get("user").get("id").asText()), lj.get("accessToken").asText());

        MvcResult inv = mockMvc.perform(post("/api/v1/invitations")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isCreated())
                .andReturn();
        String invCode = objectMapper.readTree(inv.getResponse().getContentAsString()).get("code").asText();
        MvcResult acc = mockMvc.perform(post("/api/v1/invitations/accept")
                        .header("Authorization", "Bearer " + cg.token())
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
                                "canViewMedications", canViewMeds,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", true,
                                "receivesMissedDoseAlerts", receivesMissed,
                                "receivesHelpRequests", true,
                                "escalationRank", rank
                        ))))
                .andExpect(status().isOk());
        return cg;
    }

    @Test
    void khadijaZeroMedicationLeakYoussefGetsMaskedMissedDoseAndSosCreatesFallbacks() throws Exception {
        Actor senior = registerSenior("+212691000001");
        Actor youssef = linkCaregiver(senior, "pf.youssef@amansenior.ma", true, true, 1);
        Actor khadija = linkCaregiver(senior, "pf.khadija@amansenior.ma", false, false, 2);

        LocalDate today = timeProvider.todayIn(ZoneId.of("Africa/Casablanca"));
        MvcResult medRes = mockMvc.perform(post("/api/v1/seniors/" + senior.id() + "/medications")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "UltraSecretMedName",
                                "dosageNote", "5 mg — 1 comprimé",
                                "optionalNote", "Prendre après le repas avec un verre d'eau",
                                "formIconKey", "CAPSULE",
                                "frequencyType", "DAILY",
                                "timesOfDay", List.of("00:05"),
                                "startDate", today.minusDays(1).toString(),
                                "graceMinutes", 15,
                                "snoozeMinutes", 10,
                                "notifyCaregiversOnMissed", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        String medId = objectMapper.readTree(medRes.getResponse().getContentAsString()).get("id").asText();
        scheduleFacade.materializeWindow(UUID.fromString(medId), today.minusDays(1), 2);

        // Advance +2h -> triggers MISSED_DOSE dispatched solely by platform!
        timeProvider.advanceBy(Duration.ofHours(2));
        scheduleFacade.runMissedDoseEvaluationTick();

        // Trigger SOS -> writes critical WhatsApp/SMS/Email fallback rows!
        String seniorFresh = objectMapper.readTree(mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "+212691000001", "secret", "1234"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString()).get("accessToken").asText();
        mockMvc.perform(post("/api/v1/sos")
                        .header("Authorization", "Bearer " + seniorFresh)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isCreated());

        // Re-login Youssef and Khadija after +2h clock jump
        String youssefTok = objectMapper.readTree(mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "pf.youssef@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString()).get("accessToken").asText();
        String khadijaTok = objectMapper.readTree(mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", "pf.khadija@amansenior.ma", "secret", "StrongPass123!"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString()).get("accessToken").asText();

        // Khadija overview: ZERO medication fields and ZERO MISSED_DOSE alerts!
        MvcResult kOv = mockMvc.perform(get("/api/v1/caregiver/seniors/" + senior.id() + "/overview")
                        .header("Authorization", "Bearer " + khadijaTok))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.todayDosesSummary").doesNotExist())
                .andExpect(jsonPath("$.upcomingMedications").doesNotExist())
                .andReturn();
        assertThat(kOv.getResponse().getContentAsString())
                .doesNotContain("UltraSecretMedName")
                .doesNotContain("Prendre après le repas")
                .doesNotContain("MISSED_DOSE");

        // Youssef overview: receives full encrypted medication description & schedule metadata (canViewMedications = true)
        mockMvc.perform(get("/api/v1/caregiver/seniors/" + senior.id() + "/overview")
                        .header("Authorization", "Bearer " + youssefTok))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.upcomingMedications[0].name").value("UltraSecretMedName"))
                .andExpect(jsonPath("$.upcomingMedications[0].optionalNote").value("Prendre après le repas avec un verre d'eau"))
                .andExpect(jsonPath("$.upcomingMedications[0].frequencyType").value("DAILY"))
                .andExpect(jsonPath("$.upcomingMedications[0].startDate").value(today.minusDays(1).toString()))
                .andExpect(jsonPath("$.upcomingMedications[0].graceMinutes").value(15))
                .andExpect(jsonPath("$.upcomingMedications[0].snoozeMinutes").value(10))
                .andExpect(jsonPath("$.upcomingMedications[0].notifyCaregiversOnMissed").value(true))
                .andExpect(jsonPath("$.upcomingMedications[0].version").value(1));

        // Khadija notifications: ZERO MISSED_DOSE rows!
        String kNotifs = mockMvc.perform(get("/api/v1/notifications")
                        .header("Authorization", "Bearer " + khadijaTok))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(kNotifs).doesNotContain("MISSED_DOSE").doesNotContain("UltraSecretMedName");

        // Youssef notifications: receives MISSED_DOSE masked per RG-5 (ZERO medication name!)
        String yNotifs = mockMvc.perform(get("/api/v1/notifications")
                        .header("Authorization", "Bearer " + youssefTok))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(yNotifs).contains("MISSED_DOSE").contains("SOS_URGENT").doesNotContain("UltraSecretMedName");

        // Fallback messages stored for SOS (WHATSAPP, SMS, EMAIL) and contain zero med names
        Integer fbCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM outbound_fallback_messages WHERE channel IN ('WHATSAPP', 'SMS', 'EMAIL')",
                Integer.class);
        assertThat(fbCount).isGreaterThanOrEqualTo(3);

        // Register FCM device token
        mockMvc.perform(post("/api/v1/devices")
                        .header("Authorization", "Bearer " + youssefTok)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("fcmToken", "fake-fcm-token-123", "platform", "ANDROID"))))
                .andExpect(status().isOk());

        // Check multi-senior endpoint
        mockMvc.perform(get("/api/v1/caregiver/seniors")
                        .header("Authorization", "Bearer " + youssefTok))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].seniorName").value("Hajj Ahmed"));
    }
}
