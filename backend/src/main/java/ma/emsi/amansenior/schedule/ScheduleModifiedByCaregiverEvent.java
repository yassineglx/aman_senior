package ma.emsi.amansenior.schedule;

import java.time.Instant;
import java.util.UUID;

public record ScheduleModifiedByCaregiverEvent(
        UUID seniorId,
        UUID caregiverId,
        String entityType,
        UUID entityId,
        Instant occurredAt
) {
}
