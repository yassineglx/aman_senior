package ma.emsi.amansenior.shared;

import java.util.UUID;

public record AuthenticatedPrincipal(UUID userId, Role role, String deviceId) {
}
