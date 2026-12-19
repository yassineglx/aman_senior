package ma.emsi.amansenior.identity;

import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.Role;

import java.util.List;
import java.util.Set;
import java.util.UUID;

public interface IdentityFacade {
    SeniorProfileView getSeniorProfile(UUID seniorId);

    void assertAccess(UUID actorId, Role actorRole, UUID targetSeniorId, CarePermission requiredPermission);

    Set<CarePermission> getGrantedPermissions(UUID caregiverId, UUID seniorId);

    List<UUID> getRankedAlertRecipientIds(UUID seniorId, CarePermission alertPermission);

    List<LinkedCaregiverContactDto> getActiveCaregiverContacts(UUID seniorId);

    List<UUID> getActiveSeniorIdsForCaregiver(UUID caregiverId);

    List<UUID> getAllActiveSeniorIds();

    List<TechnicalAccountSummaryDto> listTechnicalAccountSummaries(String roleFilter, String statusFilter, String query);

    TechnicalAccountSummaryDto updateAccountStatus(UUID actorId, UUID targetUserId, String status, String reason);

    UserContactInfoDto getUserContactInfo(UUID userId);

    record UserContactInfoDto(UUID id, String fullName, String email, String phone, String preferredLocale) {
    }

    record TechnicalAccountSummaryDto(
            UUID id,
            String role,
            String status,
            String maskedIdentifier,
            String preferredLocale,
            java.time.Instant lockedUntil,
            java.time.Instant createdAt
    ) {
    }
}
