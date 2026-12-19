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
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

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
@RecordApplicationEvents
class AssistanceAndSosIntegrationTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private VerificationCodeSink verificationCodeSink;
    @Autowired private ApplicationEvents events;

    private record Actor(UUID id, String token) {}

    private Actor registerSenior(String phone) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/register/senior")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Hajj Ahmed",
                                "phone", phone,
                                "pin", "1234",
                                "emergencyContactPhone", "+212600009999",
                                "cndpConsentAccepted", true
                        ))))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode j = objectMapper.readTree(r.getResponse().getContentAsString());
        return new Actor(UUID.fromString(j.get("user").get("id").asText()), j.get("accessToken").asText());
    }

    private Actor linkCaregiver(Actor senior, String email, String phone, int rank, boolean receivesHelp) throws Exception {
        mockMvc.perform(post("/api/v1/auth/register/caregiver")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "fullName", "Proche " + rank,
                                "email", email,
                                "phone", phone,
                                "password", "StrongPass123!",
                                "relationshipLabel", "Enfant",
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
                                "canViewCheckins", false,
                                "canViewMedications", false,
                                "canViewAppointments", false,
                                "canEditReminders", false,
                                "receivesAbsenceAlerts", false,
                                "receivesMissedDoseAlerts", false,
                                "receivesHelpRequests", receivesHelp,
                                "escalationRank", rank
                        ))))
                .andExpect(status().isOk());
        return cg;
    }

    @Test
    void contactsIncludeWhatsappLinksAndSosAndHelpCompleteFullLifecycle() throws Exception {
        Actor senior = registerSenior("+212681000001");
        Actor cg1 = linkCaregiver(senior, "ast.cg1@amansenior.ma", "+212681000011", 1, true);
        Actor cg2 = linkCaregiver(senior, "ast.cg2@amansenior.ma", "+212681000012", 2, true);

        // Quick contacts with tel: and WhatsApp wa.me links (RF-4.1)
        mockMvc.perform(get("/api/v1/seniors/" + senior.id() + "/contacts")
                        .header("Authorization", "Bearer " + senior.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].fullName").value("Proche 1"))
                .andExpect(jsonPath("$[0].whatsappUrl").value("https://wa.me/212681000011"))
                .andExpect(jsonPath("$[0].escalationRank").value(1));

        // Help request encrypted message (RF-4.2, RF-4.4)
        MvcResult helpRes = mockMvc.perform(post("/api/v1/assistance-requests")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "category", "GROCERIES",
                                "message", "Besoin de lait et pain svp"
                        ))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("ENVOYEE"))
                .andReturn();
        String helpId = objectMapper.readTree(helpRes.getResponse().getContentAsString()).get("id").asText();

        String rawMsg = jdbcTemplate.queryForObject(
                "SELECT message_enc FROM assistance_requests WHERE id = ?", String.class, UUID.fromString(helpId));
        assertThat(rawMsg).startsWith("v1:").doesNotContain("lait");

        // VUE -> ACCEPTEE ("Je m'en occupe") -> TERMINEE
        mockMvc.perform(put("/api/v1/assistance-requests/" + helpId + "/status")
                        .header("Authorization", "Bearer " + cg2.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "VUE"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VUE"));

        mockMvc.perform(put("/api/v1/assistance-requests/" + helpId + "/status")
                        .header("Authorization", "Bearer " + cg1.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "ACCEPTEE"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACCEPTEE"))
                .andExpect(jsonPath("$.acceptedBy").value(cg1.id().toString()));

        mockMvc.perform(put("/api/v1/assistance-requests/" + helpId + "/status")
                        .header("Authorization", "Bearer " + cg1.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("status", "TERMINEE"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("TERMINEE"));

        // Urgent SOS broadcasts SosTriggeredEvent (RF-4.3)
        MvcResult sosRes = mockMvc.perform(post("/api/v1/sos")
                        .header("Authorization", "Bearer " + senior.token())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("message", "Besoin urgent"))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.urgentSos").value(true))
                .andExpect(jsonPath("$.status").value("ENVOYEE"))
                .andReturn();
        String sosId = objectMapper.readTree(sosRes.getResponse().getContentAsString()).get("id").asText();

        assertThat(events.stream(SosTriggeredEvent.class)
                .filter(e -> e.requestId().toString().equals(sosId))
                .findFirst().orElseThrow().recipientUserIds())
                .containsExactly(cg1.id(), cg2.id());
    }
}
