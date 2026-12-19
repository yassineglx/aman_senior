package ma.emsi.amansenior.platform.internal;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.IOException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

@Component
class SseAndFcmPushHub {

    private static final Logger log = LoggerFactory.getLogger(SseAndFcmPushHub.class);

    private final boolean firebaseEnabled;
    private final ConcurrentHashMap<UUID, CopyOnWriteArrayList<SseEmitter>> emitters = new ConcurrentHashMap<>();

    SseAndFcmPushHub(@Value("${app.notifications.firebase-enabled:false}") boolean firebaseEnabled) {
        this.firebaseEnabled = firebaseEnabled;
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

    void push(UUID userId, NotificationEntity notification) {
        List<SseEmitter> list = emitters.get(userId);
        if (list != null) {
            for (SseEmitter emitter : list) {
                try {
                    emitter.send(SseEmitter.event().name("notification").data(Map.of(
                            "id", notification.getId(),
                            "type", notification.getType(),
                            "title", notification.getSafePushTitle(),
                            "body", notification.getSafePushBody(),
                            "seniorId", notification.getSeniorId() == null ? "" : notification.getSeniorId().toString()
                    )));
                } catch (IOException e) {
                    remove(userId, emitter);
                }
            }
        }
        if (firebaseEnabled) {
            log.info("Opt-in FCM dispatch ready for user={} type={} (RG-5 masked)", userId, notification.getType());
        }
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
