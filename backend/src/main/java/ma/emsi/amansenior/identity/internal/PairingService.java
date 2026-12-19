package ma.emsi.amansenior.identity.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.identity.CareLinkChangedEvent;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.DigitNormalizer;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.SecurityAuditEvent;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
class PairingService {

    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int MAX_ACTIVE_CAREGIVERS = 5;

    private final InvitationRepository invitationRepository;
    private final CareLinkRepository careLinkRepository;
    private final UserRepository userRepository;
    private final IdentityService identityService;
    private final ObjectMapper objectMapper;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    PairingService(
            InvitationRepository invitationRepository,
            CareLinkRepository careLinkRepository,
            UserRepository userRepository,
            IdentityService identityService,
            ObjectMapper objectMapper,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.invitationRepository = invitationRepository;
        this.careLinkRepository = careLinkRepository;
        this.userRepository = userRepository;
        this.identityService = identityService;
        this.objectMapper = objectMapper;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    record PrefillSeniorDto(String fullName, String phone, Short birthYear, String preferredLocale) {}
    record CreateInvitationRequest(PrefillSeniorDto prefillSenior) {}
    record InvitationResponse(UUID invitationId, String code, String qrPayload, Instant expiresAt) {}
    record InvitationPreviewResponse(String inviterName, String inviterRole, PrefillSeniorDto prefillSenior) {}
    record AcceptInvitationRequest(String code) {}
    record ConfirmLinkRequest(boolean accept) {}
    record OnboardViaQrRequest(
            String code,
            String fullName,
            String phone,
            Short birthYear,
            String preferredLocale,
            String pin,
            boolean cndpConsentAccepted,
            boolean disclaimerAccepted
    ) {}
    record PermissionsDto(
            boolean canViewCheckins,
            boolean canViewMedications,
            boolean canViewAppointments,
            boolean canEditReminders,
            boolean receivesAbsenceAlerts,
            boolean receivesMissedDoseAlerts,
            boolean receivesHelpRequests,
            int escalationRank
    ) {
        static PermissionsDto from(CareLinkEntity l) {
            return new PermissionsDto(
                    l.isCanViewCheckins(),
                    l.isCanViewMedications(),
                    l.isCanViewAppointments(),
                    l.isCanEditReminders(),
                    l.isReceivesAbsenceAlerts(),
                    l.isReceivesMissedDoseAlerts(),
                    l.isReceivesHelpRequests(),
                    l.getEscalationRank()
            );
        }
    }
    record CareLinkResponse(
            UUID id,
            UUID seniorId,
            String seniorName,
            UUID caregiverId,
            String caregiverName,
            String status,
            PermissionsDto permissions
    ) {}

    @Transactional
    InvitationResponse createInvitation(AuthenticatedPrincipal actor, CreateInvitationRequest req) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_FORBIDDEN", "Admin cannot create pairing invitations");
        }
        Instant now = timeProvider.now();
        String rawCode = generateCode();
        String normalized = normalizeCode(rawCode);
        InvitationEntity inv = new InvitationEntity();
        inv.setId(UUID.randomUUID());
        inv.setSeniorId(actor.role() == Role.SENIOR ? actor.userId() : null);
        inv.setInitiatedByUserId(actor.userId());
        inv.setCodeHash(HashUtil.sha256Hex(normalized));
        inv.setExpiresAt(now.plus(Duration.ofHours(24)));
        inv.setCreatedAt(now);
        if (req != null && req.prefillSenior() != null) {
            try {
                inv.setPrefillSeniorJson(objectMapper.writeValueAsString(req.prefillSenior()));
            } catch (Exception e) {
                throw new IllegalStateException("Failed to serialize prefillSenior", e);
            }
        }
        invitationRepository.save(inv);
        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), inv.getSeniorId(),
                "INVITATION_CREATED", "INVITATION", inv.getId(), null, now
        ));
        return new InvitationResponse(inv.getId(), rawCode, "amansenior://pair?code=" + normalized, inv.getExpiresAt());
    }

    @Transactional(readOnly = true)
    InvitationPreviewResponse previewInvitation(String rawCode) {
        InvitationEntity inv = loadUsableInvitation(rawCode);
        UserEntity inviter = userRepository.findById(inv.getInitiatedByUserId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "INVITER_NOT_FOUND", "Inviter missing"));
        PrefillSeniorDto prefill = null;
        if (inv.getPrefillSeniorJson() != null) {
            try {
                prefill = objectMapper.readValue(inv.getPrefillSeniorJson(), PrefillSeniorDto.class);
            } catch (Exception ignored) {
                prefill = null;
            }
        }
        return new InvitationPreviewResponse(inviter.getFullName(), inviter.getRole().name(), prefill);
    }

    @Transactional
    CareLinkResponse acceptInvitation(AuthenticatedPrincipal actor, AcceptInvitationRequest req) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_FORBIDDEN", "Admin cannot claim invitations");
        }
        Instant now = timeProvider.now();
        InvitationEntity inv = loadUsableInvitation(req.code());
        UserEntity initiator = userRepository.findById(inv.getInitiatedByUserId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "INVITER_NOT_FOUND", "Inviter missing"));

        UUID seniorId;
        UUID caregiverId;
        String initialStatus;
        if (inv.getSeniorId() != null && actor.role() == Role.PROCHE) {
            seniorId = inv.getSeniorId();
            caregiverId = actor.userId();
            initialStatus = "EN_ATTENTE";
        } else if (inv.getSeniorId() == null && actor.role() == Role.SENIOR && initiator.getRole() == Role.PROCHE) {
            seniorId = actor.userId();
            caregiverId = initiator.getId();
            ensureMaxActiveLimit(seniorId);
            initialStatus = "ACTIF";
        } else {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_PAIRING_ROLES", "Invitation must pair a Senior and a Caregiver");
        }

        inv.setUsedAt(now);
        inv.setClaimedByUserId(actor.userId());
        CareLinkEntity link = createCareLink(seniorId, caregiverId, initialStatus, now);
        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), seniorId,
                "CARE_LINK_CREATED", "CARE_LINK", link.getId(), "{\"status\":\"" + initialStatus + "\"}", now
        ));
        return toResponse(link);
    }

    @Transactional
    IdentityDtos.AuthTokensResponse onboardViaQr(OnboardViaQrRequest req) {
        if (!req.cndpConsentAccepted() || !req.disclaimerAccepted()) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "CONSENT_REQUIRED", "CNDP consent and disclaimer are required");
        }
        Instant now = timeProvider.now();
        InvitationEntity inv = loadUsableInvitation(req.code());
        UserEntity initiator = userRepository.findById(inv.getInitiatedByUserId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "INVITER_NOT_FOUND", "Inviter missing"));
        if (initiator.getRole() != Role.PROCHE) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_QR_INVITE", "QR onboarding requires a Caregiver invitation");
        }

        IdentityDtos.AuthTokensResponse auth = identityService.registerSenior(
                new IdentityDtos.RegisterSeniorRequest(
                        req.fullName(),
                        req.phone(),
                        req.pin(),
                        req.birthYear(),
                        req.preferredLocale(),
                        null,
                        null,
                        true
                )
        );
        identityService.acceptDisclaimer(auth.user().id());
        inv.setUsedAt(now);
        inv.setClaimedByUserId(auth.user().id());
        CareLinkEntity link = createCareLink(auth.user().id(), initiator.getId(), "ACTIF", now);
        eventPublisher.publishEvent(new SecurityAuditEvent(
                auth.user().id(), Role.SENIOR.name(), auth.user().id(),
                "SENIOR_ONBOARDED_VIA_QR", "CARE_LINK", link.getId(), null, now
        ));
        return new IdentityDtos.AuthTokensResponse(
                auth.accessToken(),
                auth.refreshToken(),
                identityService.getProfile(auth.user().id())
        );
    }

    @Transactional(readOnly = true)
    List<CareLinkResponse> listLinks(AuthenticatedPrincipal actor) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_FORBIDDEN", "Admin cannot read family links");
        }
        List<CareLinkEntity> links = actor.role() == Role.SENIOR
                ? careLinkRepository.findBySeniorIdOrderByEscalationRankAsc(actor.userId())
                : careLinkRepository.findByCaregiverIdAndStatusIn(actor.userId(), List.of("EN_ATTENTE", "ACTIF"));
        return links.stream().filter(l -> !"REVOQUE".equals(l.getStatus())).map(this::toResponse).toList();
    }

    @Transactional
    CareLinkResponse confirmLink(AuthenticatedPrincipal actor, UUID linkId, ConfirmLinkRequest req) {
        CareLinkEntity link = careLinkRepository.findById(linkId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "LINK_NOT_FOUND", "CareLink not found"));
        if (actor.role() != Role.SENIOR || !link.getSeniorId().equals(actor.userId())) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only the senior can confirm a pairing link");
        }
        Instant now = timeProvider.now();
        if (req.accept()) {
            ensureMaxActiveLimit(link.getSeniorId());
            link.setStatus("ACTIF");
            link.setActivatedAt(now);
        } else {
            link.setStatus("REVOQUE");
            link.setRevokedAt(now);
        }
        link.setUpdatedAt(now);
        eventPublisher.publishEvent(new CareLinkChangedEvent(link.getId(), link.getSeniorId(), link.getCaregiverId(), link.getStatus(), now));
        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), link.getSeniorId(),
                req.accept() ? "CARE_LINK_CONFIRMED" : "CARE_LINK_REJECTED", "CARE_LINK", link.getId(), null, now
        ));
        return toResponse(link);
    }

    @Transactional
    CareLinkResponse updatePermissions(AuthenticatedPrincipal actor, UUID linkId, PermissionsDto req) {
        CareLinkEntity link = careLinkRepository.findById(linkId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "LINK_NOT_FOUND", "CareLink not found"));
        if (actor.role() != Role.SENIOR || !link.getSeniorId().equals(actor.userId())) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only the senior can update permissions");
        }
        if ("REVOQUE".equals(link.getStatus())) {
            throw new DomainException(HttpStatus.GONE, "LINK_REVOKED", "Link has been revoked");
        }
        int rank = Math.max(1, Math.min(5, req.escalationRank() == 0 ? link.getEscalationRank() : req.escalationRank()));
        // RG-1 structural constraint: receives_missed_dose_alerts MUST be false when can_view_medications is false!
        boolean missedDoseAllowed = req.canViewMedications() && req.receivesMissedDoseAlerts();

        link.setCanViewCheckins(req.canViewCheckins());
        link.setCanViewMedications(req.canViewMedications());
        link.setCanViewAppointments(req.canViewAppointments());
        link.setCanEditReminders(req.canEditReminders());
        link.setReceivesAbsenceAlerts(req.receivesAbsenceAlerts());
        link.setReceivesMissedDoseAlerts(missedDoseAllowed);
        link.setReceivesHelpRequests(req.receivesHelpRequests());
        link.setEscalationRank((short) rank);
        link.setUpdatedAt(timeProvider.now());

        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), link.getSeniorId(),
                "CARE_LINK_PERMISSIONS_UPDATED", "CARE_LINK", link.getId(),
                "{\"canViewMedications\":" + req.canViewMedications() + ",\"receivesMissedDoseAlerts\":" + missedDoseAllowed + "}",
                timeProvider.now()
        ));
        return toResponse(link);
    }

    @Transactional
    void revokeLink(AuthenticatedPrincipal actor, UUID linkId) {
        CareLinkEntity link = careLinkRepository.findById(linkId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "LINK_NOT_FOUND", "CareLink not found"));
        boolean authorized = (actor.role() == Role.SENIOR && link.getSeniorId().equals(actor.userId()))
                || (actor.role() == Role.PROCHE && link.getCaregiverId().equals(actor.userId()));
        if (!authorized) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Not authorized to revoke this link");
        }
        Instant now = timeProvider.now();
        link.setStatus("REVOQUE");
        link.setRevokedAt(now);
        link.setUpdatedAt(now);
        eventPublisher.publishEvent(new CareLinkChangedEvent(link.getId(), link.getSeniorId(), link.getCaregiverId(), "REVOQUE", now));
        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), link.getSeniorId(),
                "CARE_LINK_REVOKED", "CARE_LINK", link.getId(), null, now
        ));
    }

    private CareLinkEntity createCareLink(UUID seniorId, UUID caregiverId, String status, Instant now) {
        long activeCount = careLinkRepository.countBySeniorIdAndStatus(seniorId, "ACTIF");
        short nextRank = (short) Math.min(5, Math.max(1, activeCount + 1));
        CareLinkEntity link = new CareLinkEntity();
        link.setId(UUID.randomUUID());
        link.setSeniorId(seniorId);
        link.setCaregiverId(caregiverId);
        link.setStatus(status);
        link.setEscalationRank(nextRank);
        link.setCreatedAt(now);
        link.setUpdatedAt(now);
        if ("ACTIF".equals(status)) {
            link.setActivatedAt(now);
        }
        return careLinkRepository.save(link);
    }

    private void ensureMaxActiveLimit(UUID seniorId) {
        if (careLinkRepository.countBySeniorIdAndStatus(seniorId, "ACTIF") >= MAX_ACTIVE_CAREGIVERS) {
            throw new DomainException(HttpStatus.CONFLICT, "MAX_CAREGIVERS_REACHED", "Maximum 5 active caregivers allowed (RG-2)");
        }
    }

    private InvitationEntity loadUsableInvitation(String rawCode) {
        String normalized = normalizeCode(rawCode);
        InvitationEntity inv = invitationRepository.findByCodeHash(HashUtil.sha256Hex(normalized))
                .orElseThrow(() -> new DomainException(HttpStatus.GONE, "INVITATION_INVALID", "Invitation invalid or expired"));
        if (inv.getUsedAt() != null || inv.getExpiresAt().isBefore(timeProvider.now())) {
            throw new DomainException(HttpStatus.GONE, "INVITATION_EXPIRED", "Invitation expired or already used");
        }
        return inv;
    }

    private String generateCode() {
        StringBuilder sb = new StringBuilder(9);
        for (int i = 0; i < 8; i++) {
            if (i == 4) sb.append('-');
            sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
        }
        return sb.toString();
    }

    private String normalizeCode(String raw) {
        if (raw == null) return "";
        return DigitNormalizer.toAsciiDigits(raw).toUpperCase().replaceAll("[^A-Z0-9]", "");
    }

    private CareLinkResponse toResponse(CareLinkEntity l) {
        String seniorName = userRepository.findById(l.getSeniorId()).map(UserEntity::getFullName).orElse("Senior");
        String cgName = userRepository.findById(l.getCaregiverId()).map(UserEntity::getFullName).orElse("Proche");
        return new CareLinkResponse(l.getId(), l.getSeniorId(), seniorName, l.getCaregiverId(), cgName, l.getStatus(), PermissionsDto.from(l));
    }
}
