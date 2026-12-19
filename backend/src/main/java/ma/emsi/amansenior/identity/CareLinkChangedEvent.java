package ma.emsi.amansenior.identity;

import java.time.Instant;
import java.util.UUID;

public record CareLinkChangedEvent(UUID linkId, UUID seniorId, UUID caregiverId, String newStatus, Instant occurredAt) {
}
