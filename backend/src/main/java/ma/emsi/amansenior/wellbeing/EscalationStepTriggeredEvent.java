package ma.emsi.amansenior.wellbeing;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record EscalationStepTriggeredEvent(
        UUID alertCaseId,
        UUID seniorId,
        int escalationLevel,
        List<UUID> recipientUserIds,
        Instant occurredAt
) {
}
