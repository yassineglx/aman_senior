package ma.emsi.amansenior.platform.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.IdentityFacade;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;

/**
 * Multi-channel critical alert fallback dispatcher (Morocco-suited AllsOK pattern):
 * - EMAIL via Spring JavaMailSender (Mailpit :1025 in Docker dev, SMTP in prod)
 * - WHATSAPP via Meta WhatsApp Cloud API (MESSAGING_FALLBACK_PROVIDER=meta_whatsapp)
 * - SMS via Twilio REST API (MESSAGING_FALLBACK_PROVIDER=twilio_sms)
 * Default zero-secret mode (mock) persists SIMULATED_SENT rows to outbound_fallback_messages.
 */
@Component
class CriticalFallbackDispatcher {

    private static final Logger log = LoggerFactory.getLogger(CriticalFallbackDispatcher.class);

    private final IdentityFacade identityFacade;
    private final OutboundFallbackRepository fallbackRepository;
    private final ObjectProvider<JavaMailSender> mailSenderProvider;
    private final ObjectMapper objectMapper;
    private final String fallbackProvider;
    private final String mailHost;
    private final String mailFrom;
    private final String whatsappPhoneNumberId;
    private final String whatsappAccessToken;
    private final String twilioAccountSid;
    private final String twilioAuthToken;
    private final String twilioFromNumber;
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(5))
            .build();

    CriticalFallbackDispatcher(
            IdentityFacade identityFacade,
            OutboundFallbackRepository fallbackRepository,
            ObjectProvider<JavaMailSender> mailSenderProvider,
            ObjectMapper objectMapper,
            @Value("${app.notifications.fallback-provider:mock}") String fallbackProvider,
            @Value("${spring.mail.host:}") String mailHost,
            @Value("${app.mail.from:alerts@amansenior.ma}") String mailFrom,
            @Value("${app.notifications.whatsapp-phone-number-id:}") String whatsappPhoneNumberId,
            @Value("${app.notifications.whatsapp-access-token:}") String whatsappAccessToken,
            @Value("${app.notifications.twilio-account-sid:}") String twilioAccountSid,
            @Value("${app.notifications.twilio-auth-token:}") String twilioAuthToken,
            @Value("${app.notifications.twilio-from-number:}") String twilioFromNumber
    ) {
        this.identityFacade = identityFacade;
        this.fallbackRepository = fallbackRepository;
        this.mailSenderProvider = mailSenderProvider;
        this.objectMapper = objectMapper;
        this.fallbackProvider = fallbackProvider;
        this.mailHost = mailHost;
        this.mailFrom = mailFrom;
        this.whatsappPhoneNumberId = whatsappPhoneNumberId;
        this.whatsappAccessToken = whatsappAccessToken;
        this.twilioAccountSid = twilioAccountSid;
        this.twilioAuthToken = twilioAuthToken;
        this.twilioFromNumber = twilioFromNumber;
    }

    void dispatchAll(NotificationEntity n, Instant now) {
        IdentityFacade.UserContactInfoDto contact = identityFacade.getUserContactInfo(n.getRecipientUserId());
        String safeBody = n.getSafePushTitle() + " — " + n.getSafePushBody();
        String fallbackDest = "recipient:" + n.getRecipientUserId();

        String emailDest = (contact != null && contact.email() != null && !contact.email().isBlank())
                ? contact.email() : fallbackDest;
        String emailStatus = sendEmailIfConfigured(emailDest, n.getSafePushTitle(), safeBody);
        fallbackRepository.save(new OutboundFallbackMessageEntity(
                UUID.randomUUID(), n.getId(), "EMAIL", fallbackDest, safeBody, emailStatus, now
        ));

        String phoneDest = (contact != null && contact.phone() != null && !contact.phone().isBlank())
                ? contact.phone() : fallbackDest;
        String waStatus = sendWhatsAppIfConfigured(phoneDest, safeBody);
        fallbackRepository.save(new OutboundFallbackMessageEntity(
                UUID.randomUUID(), n.getId(), "WHATSAPP", fallbackDest, safeBody, waStatus, now
        ));

        String smsStatus = sendSmsIfConfigured(phoneDest, safeBody);
        fallbackRepository.save(new OutboundFallbackMessageEntity(
                UUID.randomUUID(), n.getId(), "SMS", fallbackDest, safeBody, smsStatus, now
        ));
    }

    private String sendEmailIfConfigured(String to, String subject, String body) {
        JavaMailSender sender = mailSenderProvider.getIfAvailable();
        if (sender != null && mailHost != null && !mailHost.isBlank() && to.contains("@")) {
            try {
                SimpleMailMessage msg = new SimpleMailMessage();
                msg.setFrom(mailFrom);
                msg.setTo(to);
                msg.setSubject("Aman Senior — " + subject);
                msg.setText(body);
                sender.send(msg);
                return "SMTP_SENT";
            } catch (Exception ex) {
                log.warn("Critical email fallback failed for {} ({})", to, ex.getMessage());
                return "SMTP_FAILED";
            }
        }
        return "mock".equalsIgnoreCase(fallbackProvider) ? "SIMULATED_SENT" : "QUEUED_PROVIDER";
    }

    private String sendWhatsAppIfConfigured(String phone, String body) {
        if (!"meta_whatsapp".equalsIgnoreCase(fallbackProvider)) {
            return "mock".equalsIgnoreCase(fallbackProvider) ? "SIMULATED_SENT" : "QUEUED_PROVIDER";
        }
        if (whatsappPhoneNumberId.isBlank() || whatsappAccessToken.isBlank() || phone.startsWith("recipient:")) {
            return "CONFIG_REQUIRED";
        }
        try {
            String digits = phone.replaceAll("[^0-9]", "");
            String payload = objectMapper.writeValueAsString(Map.of(
                    "messaging_product", "whatsapp",
                    "to", digits,
                    "type", "text",
                    "text", Map.of("body", body)
            ));
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://graph.facebook.com/v20.0/" + whatsappPhoneNumberId + "/messages"))
                    .timeout(Duration.ofSeconds(8))
                    .header("Authorization", "Bearer " + whatsappAccessToken)
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(payload))
                    .build();
            HttpResponse<String> res = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            return res.statusCode() >= 200 && res.statusCode() < 300 ? "PROVIDER_SENT" : "PROVIDER_FAILED";
        } catch (Exception ex) {
            log.warn("Meta WhatsApp fallback error ({})", ex.getMessage());
            return "PROVIDER_FAILED";
        }
    }

    private String sendSmsIfConfigured(String phone, String body) {
        if (!"twilio_sms".equalsIgnoreCase(fallbackProvider)) {
            return "mock".equalsIgnoreCase(fallbackProvider) ? "SIMULATED_SENT" : "QUEUED_PROVIDER";
        }
        if (twilioAccountSid.isBlank() || twilioAuthToken.isBlank() || twilioFromNumber.isBlank()
                || phone.startsWith("recipient:")) {
            return "CONFIG_REQUIRED";
        }
        try {
            String form = "To=" + URLEncoder.encode(phone, StandardCharsets.UTF_8)
                    + "&From=" + URLEncoder.encode(twilioFromNumber, StandardCharsets.UTF_8)
                    + "&Body=" + URLEncoder.encode(body, StandardCharsets.UTF_8);
            String basic = Base64.getEncoder().encodeToString(
                    (twilioAccountSid + ":" + twilioAuthToken).getBytes(StandardCharsets.UTF_8)
            );
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://api.twilio.com/2010-04-01/Accounts/" + twilioAccountSid + "/Messages.json"))
                    .timeout(Duration.ofSeconds(8))
                    .header("Authorization", "Basic " + basic)
                    .header("Content-Type", "application/x-www-form-urlencoded")
                    .POST(HttpRequest.BodyPublishers.ofString(form))
                    .build();
            HttpResponse<String> res = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            return res.statusCode() >= 200 && res.statusCode() < 300 ? "PROVIDER_SENT" : "PROVIDER_FAILED";
        } catch (Exception ex) {
            log.warn("Twilio SMS fallback error ({})", ex.getMessage());
            return "PROVIDER_FAILED";
        }
    }
}
