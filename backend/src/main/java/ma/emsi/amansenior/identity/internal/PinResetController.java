package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.DigitNormalizer;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.SecurityAuditEvent;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/auth/pin-reset")
class PinResetController {

    private static final Duration RESET_EXPIRY = Duration.ofMinutes(15);

    private final UserRepository userRepository;
    private final CareLinkRepository careLinkRepository;
    private final PinResetRequestRepository pinResetRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    PinResetController(
            UserRepository userRepository,
            CareLinkRepository careLinkRepository,
            PinResetRequestRepository pinResetRepository,
            RefreshTokenRepository refreshTokenRepository,
            PasswordEncoder passwordEncoder,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.userRepository = userRepository;
        this.careLinkRepository = careLinkRepository;
        this.pinResetRepository = pinResetRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    record PinResetRequestBody(String phone, String newPin) {}

    @PostMapping("/request")
    @ResponseStatus(HttpStatus.ACCEPTED)
    @Transactional
    Map<String, Object> requestPinReset(@RequestBody PinResetRequestBody req) {
        if (req == null || req.phone() == null || req.newPin() == null) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_REQUEST", "phone and newPin are required");
        }
        String phone = DigitNormalizer.toAsciiDigits(req.phone().trim());
        String newPin = DigitNormalizer.toAsciiDigits(req.newPin().trim());
        if (!newPin.matches("\\d{4,6}")) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_PIN", "PIN must be 4 to 6 digits");
        }
        UserEntity senior = userRepository.findByPhone(phone)
                .filter(u -> u.getRole() == Role.SENIOR && "ACTIVE".equals(u.getStatus()))
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "SENIOR_NOT_FOUND", "Senior account not found"));

        List<CareLinkEntity> activeLinks = careLinkRepository.findBySeniorIdAndStatusOrderByEscalationRankAsc(senior.getId(), "ACTIF");
        if (activeLinks.isEmpty()) {
            throw new DomainException(HttpStatus.CONFLICT, "NO_ACTIVE_CAREGIVER", "An active linked caregiver is required to approve PIN reset");
        }

        Instant now = timeProvider.now();
        PinResetRequestEntity entity = new PinResetRequestEntity();
        entity.setId(UUID.randomUUID());
        entity.setSeniorId(senior.getId());
        entity.setPendingPinHash(passwordEncoder.encode(newPin));
        entity.setStatus("PENDING");
        entity.setCreatedAt(now);
        entity.setExpiresAt(now.plus(RESET_EXPIRY));
        pinResetRepository.save(entity);

        eventPublisher.publishEvent(new SecurityAuditEvent(
                senior.getId(), Role.SENIOR.name(), senior.getId(),
                "SENIOR_PIN_RESET_REQUESTED", "PIN_RESET_REQUEST", entity.getId(),
                "{\"caregiverCount\":" + activeLinks.size() + "}", now
        ));

        return Map.of(
                "requestId", entity.getId(),
                "status", "PENDING",
                "expiresAt", entity.getExpiresAt().toString(),
                "notifiedCaregivers", activeLinks.size()
        );
    }

    @GetMapping("/pending")
    @Transactional(readOnly = true)
    List<Map<String, Object>> listPendingForCaregiver(@AuthenticationPrincipal AuthenticatedPrincipal actor) {
        if (actor.role() != Role.PROCHE) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PROCHE_ONLY", "Only linked caregivers can review PIN reset requests");
        }
        List<UUID> seniorIds = careLinkRepository.findByCaregiverIdAndStatusIn(actor.userId(), List.of("ACTIF"))
                .stream().map(CareLinkEntity::getSeniorId).toList();
        if (seniorIds.isEmpty()) {
            return List.of();
        }
        Instant now = timeProvider.now();
        return pinResetRepository.findBySeniorIdInAndStatusOrderByCreatedAtDesc(seniorIds, "PENDING").stream()
                .filter(r -> r.getExpiresAt().isAfter(now))
                .map(r -> {
                    String name = userRepository.findById(r.getSeniorId()).map(UserEntity::getFullName).orElse("Senior");
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("requestId", r.getId());
                    m.put("seniorId", r.getSeniorId());
                    m.put("seniorName", name);
                    m.put("expiresAt", r.getExpiresAt().toString());
                    m.put("createdAt", r.getCreatedAt().toString());
                    return m;
                }).toList();
    }

    @PostMapping("/{requestId}/approve")
    @Transactional
    Map<String, Object> approvePinReset(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID requestId
    ) {
        if (actor.role() != Role.PROCHE) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PROCHE_ONLY", "Only an active linked caregiver can approve PIN reset");
        }
        PinResetRequestEntity req = pinResetRepository.findById(requestId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "PIN_RESET_NOT_FOUND", "PIN reset request not found"));
        boolean linkedActive = careLinkRepository
                .findFirstBySeniorIdAndCaregiverIdAndStatusIn(req.getSeniorId(), actor.userId(), List.of("ACTIF"))
                .isPresent();
        if (!linkedActive) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Active care link required to approve PIN reset");
        }
        Instant now = timeProvider.now();
        if (!"PENDING".equals(req.getStatus())) {
            throw new DomainException(HttpStatus.CONFLICT, "REQUEST_ALREADY_RESOLVED", "PIN reset request is no longer pending");
        }
        if (!req.getExpiresAt().isAfter(now)) {
            req.setStatus("EXPIRED");
            req.setResolvedAt(now);
            throw new DomainException(HttpStatus.GONE, "PIN_RESET_EXPIRED", "PIN reset request has expired");
        }

        UserEntity senior = userRepository.findById(req.getSeniorId())
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "SENIOR_NOT_FOUND", "Senior not found"));
        senior.setSecretHash(req.getPendingPinHash());
        senior.setFailedLoginAttempts((short) 0);
        senior.setLockedUntil(null);
        senior.setTokenVersion(senior.getTokenVersion() + 1);
        senior.setUpdatedAt(now);

        // Revoke all prior senior refresh tokens immediately (RF-1.5)!
        refreshTokenRepository.revokeAllForUser(senior.getId(), now);

        req.setStatus("APPROVED");
        req.setApprovedBy(actor.userId());
        req.setResolvedAt(now);

        eventPublisher.publishEvent(new SecurityAuditEvent(
                actor.userId(), actor.role().name(), senior.getId(),
                "SENIOR_PIN_RESET_APPROVED", "PIN_RESET_REQUEST", req.getId(),
                "{\"seniorTokensRevoked\":true}", now
        ));

        return Map.of(
                "requestId", req.getId(),
                "seniorId", senior.getId(),
                "status", "APPROVED",
                "approvedAt", now.toString(),
                "priorTokensRevoked", true
        );
    }
}
