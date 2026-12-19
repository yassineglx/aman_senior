package ma.emsi.amansenior.wellbeing;

import java.time.Instant;
import java.util.UUID;

public record AlertCaseResolvedEvent(UUID alertCaseId, UUID seniorId, String resolutionNote, Instant occurredAt) {
}
