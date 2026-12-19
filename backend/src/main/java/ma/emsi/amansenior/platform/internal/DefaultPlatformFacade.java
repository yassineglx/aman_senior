package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.platform.PlatformFacade;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
class DefaultPlatformFacade implements PlatformFacade {
    @Override
    public void recordSecurityAudit(UUID actorUserId, String action, UUID targetSeniorId) {
        // Implemented in BE-02 / BE-06
    }
}
