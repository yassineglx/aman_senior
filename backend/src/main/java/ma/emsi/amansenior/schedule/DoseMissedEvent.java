package ma.emsi.amansenior.schedule;

import java.time.Instant;
import java.util.UUID;

/**
 * Emitted ONCE per missed dose (RG-3). Contains ZERO medication names (RG-5).
 * Sole dispatcher for MISSED_DOSE caregiver alerts is the platform module (BE-06).
 */
public record DoseMissedEvent(
        UUID doseEventId,
        UUID medicationId,
        UUID seniorId,
        Instant scheduledAt,
        Instant occurredAt
) {
}
