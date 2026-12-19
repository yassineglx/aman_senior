package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.shared.SecurityAuditEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

import java.util.UUID;

@Component
class AuditEventListener {

    private final AuditLogRepository auditLogRepository;

    AuditEventListener(AuditLogRepository auditLogRepository) {
        this.auditLogRepository = auditLogRepository;
    }

    @EventListener
    void onSecurityAudit(SecurityAuditEvent event) {
        auditLogRepository.save(new AuditLogEntity(
                UUID.randomUUID(),
                event.actorUserId(),
                event.actorRole(),
                event.seniorId(),
                event.action(),
                event.targetType(),
                event.targetId(),
                event.metadataJson(),
                event.occurredAt()
        ));
    }
}
