package ma.emsi.amansenior.assistance;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record AssistanceRequestedEvent(
        UUID requestId,
        UUID seniorId,
        String category,
        List<UUID> recipientUserIds,
        Instant occurredAt
) {
}
