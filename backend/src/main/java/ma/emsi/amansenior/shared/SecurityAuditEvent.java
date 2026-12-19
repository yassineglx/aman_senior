package ma.emsi.amansenior.shared;

import java.time.Instant;
import java.util.UUID;

public record SecurityAuditEvent(
        UUID actorUserId,
        String actorRole,
        UUID seniorId,
        String action,
        String targetType,
        UUID targetId,
        String metadataJson,
        Instant occurredAt
) {
}
