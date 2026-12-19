package ma.emsi.amansenior.identity;

import java.util.UUID;

public record SeniorProfileView(
        UUID id,
        String fullName,
        String phone,
        String preferredLocale,
        String timezone,
        String emergencyContactPhone
) {
}
