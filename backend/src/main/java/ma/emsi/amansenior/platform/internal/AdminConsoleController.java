package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin")
class AdminConsoleController {

    private final IdentityFacade identityFacade;
    private final NotificationRepository notificationRepository;
    private final AuditLogRepository auditLogRepository;
    private final SseAndFcmPushHub pushHub;
    private final TimeProvider timeProvider;

    AdminConsoleController(
            IdentityFacade identityFacade,
            NotificationRepository notificationRepository,
            AuditLogRepository auditLogRepository,
            SseAndFcmPushHub pushHub,
            TimeProvider timeProvider
    ) {
        this.identityFacade = identityFacade;
        this.notificationRepository = notificationRepository;
        this.auditLogRepository = auditLogRepository;
        this.pushHub = pushHub;
        this.timeProvider = timeProvider;
    }

    private void assertAdmin(AuthenticatedPrincipal actor) {
        if (actor == null) {
            throw new DomainException(HttpStatus.UNAUTHORIZED, "AUTH_REQUIRED", "Authentication required");
        }
        if (actor.role() != Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_ONLY", "Technical ADMIN role required");
        }
    }

    @GetMapping("/system-health")
    Map<String, Object> systemHealth(@AuthenticationPrincipal AuthenticatedPrincipal actor) {
        assertAdmin(actor);
        long sent = notificationRepository.countByDeliveryStatus("SENT");
        long delivered = notificationRepository.countByDeliveryStatus("DELIVERED");
        long read = notificationRepository.countByDeliveryStatus("READ");
        long failed = notificationRepository.countByDeliveryStatus("FAILED");
        long total = sent + delivered + read + failed;
        double failureRate = total == 0 ? 0.0 : Math.round((failed * 10000.0) / total) / 100.0;

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("status", "UP");
        res.put("checkedAtUtc", timeProvider.now().toString());
        res.put("transportMode", pushHub.isFirebaseEnabled() ? "FCM+SSE" : "SSE+MOCK_FALLBACK");
        res.put("deliveryMetrics", Map.of(
                "sent", sent,
                "delivered", delivered,
                "read", read,
                "failed", failed,
                "failureRatePercent", failureRate
        ));
        res.put("privacyBlind", true);
        return res;
    }

    @GetMapping("/users")
    List<IdentityFacade.TechnicalAccountSummaryDto> listUsers(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestParam(required = false) String role,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String q
    ) {
        assertAdmin(actor);
        return identityFacade.listTechnicalAccountSummaries(role, status, q);
    }

    record UpdateUserStatusRequest(String status, String reason) {}

    @PutMapping("/users/{userId}/status")
    IdentityFacade.TechnicalAccountSummaryDto updateUserStatus(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID userId,
            @RequestBody UpdateUserStatusRequest request
    ) {
        assertAdmin(actor);
        return identityFacade.updateAccountStatus(
                actor.userId(),
                userId,
                request == null ? null : request.status(),
                request == null ? null : request.reason()
        );
    }

    @GetMapping("/audit-logs")
    List<Map<String, Object>> listAuditLogs(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestParam(required = false) String action
    ) {
        assertAdmin(actor);
        List<AuditLogEntity> rows = (action == null || action.isBlank())
                ? auditLogRepository.findTop100ByOrderByCreatedAtDesc()
                : auditLogRepository.findTop100ByActionOrderByCreatedAtDesc(action.trim().toUpperCase());
        return rows.stream().map(a -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", a.getId());
            m.put("actorUserId", a.getActorUserId());
            m.put("actorRole", a.getActorRole());
            m.put("action", a.getAction());
            m.put("targetType", a.getTargetType());
            m.put("targetId", a.getTargetId());
            m.put("createdAt", a.getCreatedAt().toString());
            return m;
        }).toList();
    }
}
