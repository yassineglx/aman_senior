package ma.emsi.amansenior.identity;

import java.time.Instant;
import java.util.UUID;

public record UserAccountAnonymizedEvent(UUID userId, Instant occurredAt) {
}
