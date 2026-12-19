package ma.emsi.amansenior.platform;

import java.util.UUID;

public interface PlatformFacade {
    void recordSecurityAudit(UUID actorUserId, String action, UUID targetSeniorId);
}
