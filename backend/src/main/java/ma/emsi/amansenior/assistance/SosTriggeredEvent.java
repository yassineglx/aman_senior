package ma.emsi.amansenior.assistance;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record SosTriggeredEvent(
        UUID requestId,
        UUID seniorId,
        List<UUID> recipientUserIds,
        Instant occurredAt
) {
}
