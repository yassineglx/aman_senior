package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.identity.SeniorProfileView;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
class DefaultIdentityFacade implements IdentityFacade {

    private final UserRepository userRepository;

    DefaultIdentityFacade(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Override
    public SeniorProfileView getSeniorProfile(UUID seniorId) {
        UserEntity user = userRepository.findById(seniorId)
                .filter(u -> u.getRole() == Role.SENIOR && "ACTIVE".equals(u.getStatus()))
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "SENIOR_NOT_FOUND", "Senior not found"));
        return new SeniorProfileView(
                user.getId(),
                user.getFullName(),
                user.getPhone(),
                user.getPreferredLocale(),
                user.getTimezone(),
                user.getEmergencyContactPhone()
        );
    }

    @Override
    public void assertAccess(UUID actorId, Role actorRole, UUID targetSeniorId, CarePermission requiredPermission) {
        if (actorId == null || actorRole == null || targetSeniorId == null) {
            throw new DomainException(HttpStatus.UNAUTHORIZED, "AUTH_REQUIRED", "Authentication required");
        }
        if (actorRole == Role.ADMIN) {
            throw new DomainException(
                    HttpStatus.FORBIDDEN,
                    "ADMIN_PERSONAL_DATA_BLINDNESS",
                    "ADMIN has zero access to personal schedules or check-ins"
            );
        }
        if (actorRole == Role.SENIOR && actorId.equals(targetSeniorId)) {
            return;
        }
        throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Access denied");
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
