package ma.emsi.amansenior.platform.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

@Component
class SseAndFcmPushHub {

    private static final Logger log = LoggerFactory.getLogger(SseAndFcmPushHub.class);

    private final boolean firebaseEnabled;
    private final String fcmProjectId;
    private final String fcmAccessToken;
    private final DeviceTokenRepository deviceTokenRepository;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(5))
            .build();
    private final ConcurrentHashMap<UUID, CopyOnWriteArrayList<SseEmitter>> emitters = new ConcurrentHashMap<>();

    SseAndFcmPushHub(
            @Value("${app.notifications.firebase-enabled:false}") boolean firebaseEnabled,
            @Value("${app.notifications.fcm-project-id:}") String fcmProjectId,
            @Value("${app.notifications.fcm-oauth-token:}") String fcmAccessToken,
            DeviceTokenRepository deviceTokenRepository,
            ObjectMapper objectMapper
    ) {
        this.firebaseEnabled = firebaseEnabled;
        this.fcmProjectId = fcmProjectId;
        this.fcmAccessToken = fcmAccessToken;
        this.deviceTokenRepository = deviceTokenRepository;
        this.objectMapper = objectMapper;
    }

    SseEmitter subscribe(UUID userId) {
        SseEmitter emitter = new SseEmitter(30 * 60 * 1000L);
        emitters.computeIfAbsent(userId, k -> new CopyOnWriteArrayList<>()).add(emitter);
        emitter.onCompletion(() -> remove(userId, emitter));
        emitter.onTimeout(() -> remove(userId, emitter));
        emitter.onError(ex -> remove(userId, emitter));
        try {
            emitter.send(SseEmitter.event().name("connected").data(Map.of(
                    "firebaseEnabled", firebaseEnabled,
                    "transport", firebaseEnabled ? "FCM+SSE" : "SSE"
            )));
        } catch (IOException ignored) {
            remove(userId, emitter);
        }
        return emitter;
    }

    boolean push(UUID userId, NotificationEntity notification) {
        boolean deliveredAny = false;
        List<SseEmitter> list = emitters.get(userId);
        if (list != null) {
            for (SseEmitter emitter : list) {
                try {
                    emitter.send(SseEmitter.event().name("notification").data(Map.of(
                            "id", notification.getId(),
                            "type", notification.getType(),
                            "title", notification.getSafePushTitle(),
                            "body", notification.getSafePushBody(),
                            "referenceId", notification.getReferenceId() == null ? "" : notification.getReferenceId().toString(),
                            "seniorId", notification.getSeniorId() == null ? "" : notification.getSeniorId().toString()
                    )));
                    deliveredAny = true;
                } catch (IOException e) {
                    remove(userId, emitter);
                }
            }
        }
        if (firebaseEnabled) {
            deliveredAny = sendViaFcmHttpV1(userId, notification) || deliveredAny;
        }
        return deliveredAny;
    }

    private boolean sendViaFcmHttpV1(UUID userId, NotificationEntity notification) {
        List<DeviceTokenEntity> tokens = deviceTokenRepository.findByUserId(userId);
        if (tokens.isEmpty() || fcmProjectId == null || fcmProjectId.isBlank()
                || fcmAccessToken == null || fcmAccessToken.isBlank()) {
            log.info("Opt-in FCM enabled for user={} type={} (awaiting registered device tokens / FCM_PROJECT_ID / FCM_OAUTH_TOKEN)",
                    userId, notification.getType());
            return false;
        }
        boolean anySent = false;
        for (DeviceTokenEntity token : tokens) {
            try {
                // Strictly RG-5 safe payload (no medication names or clinical motifs!)
                Map<String, Object> body = Map.of(
                        "message", Map.of(
                                "token", token.getFcmToken(),
                                "notification", Map.of(
                                        "title", notification.getSafePushTitle(),
                                        "body", notification.getSafePushBody()
                                ),
                                "data", Map.of(
                                        "notificationId", notification.getId().toString(),
                                        "type", notification.getType(),
                                        "seniorId", notification.getSeniorId() == null ? "" : notification.getSeniorId().toString()
                                )
                        )
                );
                String json = objectMapper.writeValueAsString(body);
                HttpRequest req = HttpRequest.newBuilder()
                        .uri(URI.create("https://fcm.googleapis.com/v1/projects/" + fcmProjectId + "/messages:send"))
                        .timeout(Duration.ofSeconds(8))
                        .header("Authorization", "Bearer " + fcmAccessToken)
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(json))
                        .build();
                HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
                if (resp.statusCode() >= 200 && resp.statusCode() < 300) {
                    anySent = true;
                } else {
                    log.warn("FCM HTTP v1 rejected push for user={} status={}", userId, resp.statusCode());
                }
            } catch (Exception ex) {
                log.warn("FCM HTTP v1 error for user={} ({})", userId, ex.getMessage());
            }
        }
        return anySent;
    }

    private void remove(UUID userId, SseEmitter emitter) {
        List<SseEmitter> list = emitters.get(userId);
        if (list != null) {
            list.remove(emitter);
        }
    }

    boolean isFirebaseEnabled() {
        return firebaseEnabled;
    }
}
