package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.Role;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
class DefaultIdentityFacade implements IdentityFacade {
    @Override
    public void assertAccess(UUID actorId, Role actorRole, UUID targetSeniorId, CarePermission requiredPermission) {
        throw new UnsupportedOperationException("Implemented in BE-01 / BE-02");
    }

    @Override
    public Set<CarePermission> getGrantedPermissions(UUID caregiverId, UUID seniorId) {
        return Set.of();
    }

    @Override
    public List<UUID> getRankedAlertRecipientIds(UUID seniorId, CarePermission alertPermission) {
        return List.of();
    }
}
