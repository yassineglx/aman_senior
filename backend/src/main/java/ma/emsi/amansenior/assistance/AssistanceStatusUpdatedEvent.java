package ma.emsi.amansenior.assistance;

import java.time.Instant;
import java.util.UUID;

public record AssistanceStatusUpdatedEvent(
        UUID requestId,
        UUID seniorId,
        String newStatus,
        UUID actorUserId,
        Instant occurredAt
) {
}
