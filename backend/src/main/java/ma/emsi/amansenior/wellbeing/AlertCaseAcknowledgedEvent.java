package ma.emsi.amansenior.wellbeing;

import java.time.Instant;
import java.util.UUID;

public record AlertCaseAcknowledgedEvent(UUID alertCaseId, UUID seniorId, UUID caregiverId, Instant occurredAt) {
}
