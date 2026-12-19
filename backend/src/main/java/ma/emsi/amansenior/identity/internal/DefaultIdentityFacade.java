package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.identity.LinkedCaregiverContactDto;
import ma.emsi.amansenior.identity.SeniorProfileView;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.SecurityAuditEvent;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
class DefaultIdentityFacade implements IdentityFacade {

    private final UserRepository userRepository;
    private final CareLinkRepository careLinkRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    DefaultIdentityFacade(
            UserRepository userRepository,
            CareLinkRepository careLinkRepository,
            RefreshTokenRepository refreshTokenRepository,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.userRepository = userRepository;
        this.careLinkRepository = careLinkRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    @Override
    @Transactional(readOnly = true)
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
    @Transactional(readOnly = true)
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
        if (actorRole == Role.PROCHE) {
            Set<CarePermission> granted = getGrantedPermissions(actorId, targetSeniorId);
            if (requiredPermission == null && isActiveLink(actorId, targetSeniorId)) {
                return;
            }
            if (requiredPermission != null && granted.contains(requiredPermission)) {
                return;
            }
        }
        throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Access denied");
    }

    @Override
    @Transactional(readOnly = true)
    public Set<CarePermission> getGrantedPermissions(UUID caregiverId, UUID seniorId) {
        return careLinkRepository.findFirstBySeniorIdAndCaregiverIdAndStatusIn(seniorId, caregiverId, List.of("ACTIF"))
                .map(this::toPermissionSet)
                .orElse(Set.of());
    }

    @Override
    @Transactional(readOnly = true)
    public List<UUID> getRankedAlertRecipientIds(UUID seniorId, CarePermission alertPermission) {
        return careLinkRepository.findBySeniorIdAndStatusOrderByEscalationRankAsc(seniorId, "ACTIF").stream()
                .filter(l -> toPermissionSet(l).contains(alertPermission))
                .map(CareLinkEntity::getCaregiverId)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<LinkedCaregiverContactDto> getActiveCaregiverContacts(UUID seniorId) {
        return careLinkRepository.findBySeniorIdAndStatusOrderByEscalationRankAsc(seniorId, "ACTIF").stream()
                .map(l -> userRepository.findById(l.getCaregiverId())
                        .filter(u -> "ACTIVE".equals(u.getStatus()))
                        .map(u -> new LinkedCaregiverContactDto(
                                u.getId(), u.getFullName(), u.getRelationshipLabel(), u.getPhone(), l.getEscalationRank()
                        ))
                        .orElse(null))
                .filter(c -> c != null)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<UUID> getActiveSeniorIdsForCaregiver(UUID caregiverId) {
        return careLinkRepository.findByCaregiverIdAndStatusIn(caregiverId, List.of("ACTIF")).stream()
                .map(CareLinkEntity::getSeniorId)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<UUID> getAllActiveSeniorIds() {
        return userRepository.findByRoleAndStatus(Role.SENIOR, "ACTIVE").stream()
                .map(UserEntity::getId)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public UserContactInfoDto getUserContactInfo(UUID userId) {
        return userRepository.findById(userId)
                .map(u -> new UserContactInfoDto(
                        u.getId(), u.getFullName(), u.getEmail(), u.getPhone(), u.getPreferredLocale()
                ))
                .orElse(null);
    }

    @Override
    @Transactional(readOnly = true)
    public List<TechnicalAccountSummaryDto> listTechnicalAccountSummaries(String roleFilter, String statusFilter, String query) {
        String q = query == null ? "" : query.trim().toLowerCase();
        return userRepository.findAll().stream()
                .filter(u -> roleFilter == null || roleFilter.isBlank() || u.getRole().name().equalsIgnoreCase(roleFilter.trim()))
                .filter(u -> statusFilter == null || statusFilter.isBlank() || u.getStatus().equalsIgnoreCase(statusFilter.trim()))
                .filter(u -> q.isEmpty()
                        || u.getId().toString().toLowerCase().contains(q)
                        || maskIdentifier(u).toLowerCase().contains(q))
                .map(this::toTechnicalSummary)
                .toList();
    }

    @Override
    @Transactional
    public TechnicalAccountSummaryDto updateAccountStatus(UUID actorId, UUID targetUserId, String status, String reason) {
        if (status == null || (!"ACTIVE".equalsIgnoreCase(status) && !"BLOCKED".equalsIgnoreCase(status))) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_STATUS", "Status must be ACTIVE or BLOCKED");
        }
        UserEntity target = userRepository.findById(targetUserId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "User not found"));
        String normalized = status.toUpperCase();
        java.time.Instant now = timeProvider.now();
        target.setStatus(normalized);
        target.setUpdatedAt(now);
        if ("BLOCKED".equals(normalized)) {
            target.setTokenVersion(target.getTokenVersion() + 1);
            refreshTokenRepository.revokeAllForUser(target.getId(), now);
        }
        String safeReason = reason == null ? "" : reason.replace("\"", "'");
        eventPublisher.publishEvent(new SecurityAuditEvent(
                actorId, Role.ADMIN.name(), null,
                "ADMIN_ACCOUNT_STATUS_" + normalized, "USER", target.getId(),
                "{\"reason\":\"" + safeReason + "\"}", now
        ));
        return toTechnicalSummary(target);
    }

    private TechnicalAccountSummaryDto toTechnicalSummary(UserEntity u) {
        return new TechnicalAccountSummaryDto(
                u.getId(),
                u.getRole().name(),
                u.getStatus(),
                maskIdentifier(u),
                u.getPreferredLocale(),
                u.getLockedUntil(),
                u.getCreatedAt()
        );
    }

    private String maskIdentifier(UserEntity u) {
        if (u.getEmail() != null && u.getEmail().contains("@")) {
            int at = u.getEmail().indexOf('@');
            return u.getEmail().charAt(0) + "***" + u.getEmail().substring(at);
        }
        if (u.getPhone() != null && u.getPhone().length() >= 4) {
            return "***" + u.getPhone().substring(u.getPhone().length() - 4);
        }
        return "masked";
    }

    private boolean isActiveLink(UUID caregiverId, UUID seniorId) {
        return careLinkRepository.findFirstBySeniorIdAndCaregiverIdAndStatusIn(seniorId, caregiverId, List.of("ACTIF")).isPresent();
    }

    private Set<CarePermission> toPermissionSet(CareLinkEntity l) {
        EnumSet<CarePermission> perms = EnumSet.noneOf(CarePermission.class);
        if (l.isCanViewCheckins()) perms.add(CarePermission.CAN_VIEW_CHECKINS);
        if (l.isCanViewMedications()) perms.add(CarePermission.CAN_VIEW_MEDICATIONS);
        if (l.isCanViewAppointments()) perms.add(CarePermission.CAN_VIEW_APPOINTMENTS);
        if (l.isCanEditReminders()) perms.add(CarePermission.CAN_EDIT_REMINDERS);
        if (l.isReceivesAbsenceAlerts()) perms.add(CarePermission.RECEIVES_ABSENCE_ALERTS);
        if (l.isCanViewMedications() && l.isReceivesMissedDoseAlerts()) perms.add(CarePermission.RECEIVES_MISSED_DOSE_ALERTS);
        if (l.isReceivesHelpRequests()) perms.add(CarePermission.RECEIVES_HELP_REQUESTS);
        return perms;
    }
}
