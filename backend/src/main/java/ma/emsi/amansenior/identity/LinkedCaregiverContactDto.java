package ma.emsi.amansenior.identity;

import java.util.UUID;

public record LinkedCaregiverContactDto(
        UUID caregiverId,
        String fullName,
        String relationshipLabel,
        String phone,
        int escalationRank
) {
}
