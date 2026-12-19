package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
class NotificationController {

    private final NotificationRepository notificationRepository;
    private final DeviceTokenRepository deviceTokenRepository;
    private final SseAndFcmPushHub pushHub;
    private final TimeProvider timeProvider;

    NotificationController(
            NotificationRepository notificationRepository,
            DeviceTokenRepository deviceTokenRepository,
            SseAndFcmPushHub pushHub,
            TimeProvider timeProvider
    ) {
        this.notificationRepository = notificationRepository;
        this.deviceTokenRepository = deviceTokenRepository;
        this.pushHub = pushHub;
        this.timeProvider = timeProvider;
    }

    record RegisterDeviceRequest(String fcmToken, String platform) {}

    @GetMapping("/notifications")
    List<Map<String, Object>> listNotifications(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestParam(defaultValue = "false") boolean unreadOnly
    ) {
        List<NotificationEntity> rows = unreadOnly
                ? notificationRepository.findByRecipientUserIdAndReadAtIsNullOrderByCreatedAtDesc(actor.userId())
                : notificationRepository.findByRecipientUserIdOrderByCreatedAtDesc(actor.userId());
        return rows.stream().map(n -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", n.getId());
            m.put("seniorId", n.getSeniorId());
            m.put("type", n.getType());
            m.put("referenceId", n.getReferenceId());
            m.put("title", n.getSafePushTitle());
            m.put("body", n.getSafePushBody());
            m.put("deliveryStatus", n.getDeliveryStatus());
            m.put("readAt", n.getReadAt());
            m.put("createdAt", n.getCreatedAt().toString());
            return m;
        }).toList();
    }

    @PutMapping("/notifications/{notificationId}/read")
    Map<String, Object> markRead(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID notificationId
    ) {
        NotificationEntity n = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "NOTIFICATION_NOT_FOUND", "Notification not found"));
        if (!n.getRecipientUserId().equals(actor.userId())) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Access denied");
        }
        Instant now = timeProvider.now();
        n.setReadAt(now);
        n.setDeliveryStatus("READ");
        notificationRepository.save(n);
        return Map.of("id", n.getId(), "readAt", now.toString(), "deliveryStatus", "READ");
    }

    @GetMapping(value = "/notifications/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    SseEmitter stream(@AuthenticationPrincipal AuthenticatedPrincipal actor) {
        return pushHub.subscribe(actor.userId());
    }

    @PostMapping("/devices")
    Map<String, Object> registerDevice(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestBody RegisterDeviceRequest request
    ) {
        if (request.fcmToken() == null || request.fcmToken().isBlank()) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_TOKEN", "fcmToken is required");
        }
        Instant now = timeProvider.now();
        DeviceTokenEntity token = deviceTokenRepository.findByFcmToken(request.fcmToken().trim())
                .orElseGet(() -> {
                    DeviceTokenEntity t = new DeviceTokenEntity();
                    t.setId(UUID.randomUUID());
                    t.setFcmToken(request.fcmToken().trim());
                    return t;
                });
        token.setUserId(actor.userId());
        token.setPlatform(request.platform() == null ? "ANDROID" : request.platform().toUpperCase());
        token.setLastSeenAt(now);
        deviceTokenRepository.save(token);
        return Map.of("registered", true, "firebaseEnabled", pushHub.isFirebaseEnabled());
    }
}
