package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.UserAccountAnonymizedEvent;
import ma.emsi.amansenior.identity.VerificationCodeSink;
import ma.emsi.amansenior.shared.DigitNormalizer;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Service
class IdentityService {

    private static final Set<String> LOCALES = Set.of("fr", "ar", "ar_MA");
    private static final Set<String> THEMES = Set.of("LIGHT", "DARK", "HIGH_CONTRAST");

    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtTokenService jwtTokenService;
    private final VerificationCodeSink verificationCodeSink;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    IdentityService(
            UserRepository userRepository,
            RefreshTokenRepository refreshTokenRepository,
            PasswordEncoder passwordEncoder,
            JwtTokenService jwtTokenService,
            VerificationCodeSink verificationCodeSink,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.userRepository = userRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtTokenService = jwtTokenService;
        this.verificationCodeSink = verificationCodeSink;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    @Transactional
    IdentityDtos.AuthTokensResponse registerSenior(IdentityDtos.RegisterSeniorRequest req) {
        String phone = DigitNormalizer.toAsciiDigits(req.phone().trim());
        String pin = DigitNormalizer.toAsciiDigits(req.pin().trim());
        if (!pin.matches("\\d{4,6}")) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_PIN", "PIN must be 4 to 6 digits");
        }
        if (userRepository.existsByPhone(phone)) {
            throw new DomainException(HttpStatus.CONFLICT, "PHONE_ALREADY_EXISTS", "Phone already registered");
        }
        Instant now = timeProvider.now();
        UserEntity user = new UserEntity();
        user.setId(UUID.randomUUID());
        user.setRole(Role.SENIOR);
        user.setFullName(req.fullName().trim());
        user.setPhone(phone);
        user.setEmailVerified(true);
        user.setSecretHash(passwordEncoder.encode(pin));
        user.setBirthYear(req.birthYear());
        user.setEmergencyContactPhone(DigitNormalizer.toAsciiDigits(req.emergencyContactPhone()));
        user.setPreferredLocale(normalizeLocale(req.preferredLocale(), "fr"));
        user.setFontScale(clampFontScale(req.fontScale()));
        user.setCndpConsentAcceptedAt(now);
        user.setCreatedAt(now);
        user.setUpdatedAt(now);
        userRepository.save(user);
        return issueTokenPair(user, UUID.randomUUID(), now);
    }

    @Transactional
    IdentityDtos.CaregiverRegistrationResponse registerCaregiver(IdentityDtos.RegisterCaregiverRequest req) {
        String email = req.email().trim().toLowerCase();
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new DomainException(HttpStatus.CONFLICT, "EMAIL_ALREADY_EXISTS", "Email already registered");
        }
        String phone = req.phone() == null || req.phone().isBlank()
                ? null
                : DigitNormalizer.toAsciiDigits(req.phone().trim());
        if (phone != null && userRepository.existsByPhone(phone)) {
            throw new DomainException(HttpStatus.CONFLICT, "PHONE_ALREADY_EXISTS", "Phone already registered");
        }
        Instant now = timeProvider.now();
        String code = HashUtil.randomSixDigitCode();

        UserEntity user = new UserEntity();
        user.setId(UUID.randomUUID());
        user.setRole(Role.PROCHE);
        user.setFullName(req.fullName().trim());
        user.setEmail(email);
        user.setPhone(phone);
        user.setEmailVerified(false);
        user.setEmailVerificationCodeHash(HashUtil.sha256Hex(code));
        user.setEmailVerificationExpiresAt(now.plus(Duration.ofHours(24)));
        user.setSecretHash(passwordEncoder.encode(req.password()));
        user.setRelationshipLabel(req.relationshipLabel());
        user.setPreferredLocale(normalizeLocale(req.preferredLocale(), "fr"));
        user.setFontScale(new BigDecimal("1.00"));
        user.setCndpConsentAcceptedAt(now);
        user.setCreatedAt(now);
        user.setUpdatedAt(now);
        userRepository.save(user);

        verificationCodeSink.sendCode(email, code);
        return new IdentityDtos.CaregiverRegistrationResponse(user.getId(), email, true);
    }

    @Transactional
    void verifyEmail(IdentityDtos.VerifyEmailRequest req) {
        String email = req.email().trim().toLowerCase();
        String code = DigitNormalizer.toAsciiDigits(req.code().trim());
        UserEntity user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "Account not found"));
        if (user.isEmailVerified()) {
            return;
        }
        Instant now = timeProvider.now();
        if (user.getEmailVerificationExpiresAt() == null || user.getEmailVerificationExpiresAt().isBefore(now)) {
            throw new DomainException(HttpStatus.GONE, "CODE_EXPIRED", "Verification code expired");
        }
        if (!HashUtil.sha256Hex(code).equals(user.getEmailVerificationCodeHash())) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_CODE", "Invalid verification code");
        }
        user.setEmailVerified(true);
        user.setEmailVerificationCodeHash(null);
        user.setEmailVerificationExpiresAt(null);
        user.setUpdatedAt(now);
    }

    @Transactional(noRollbackFor = DomainException.class)
    IdentityDtos.AuthTokensResponse login(IdentityDtos.LoginRequest req) {
        Instant now = timeProvider.now();
        String rawId = req.identifier().trim();
        Optional<UserEntity> found = rawId.contains("@")
                ? userRepository.findByEmailIgnoreCase(rawId.toLowerCase())
                : userRepository.findByPhone(DigitNormalizer.toAsciiDigits(rawId));

        UserEntity user = found.orElseThrow(
                () -> new DomainException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Invalid credentials")
        );
        if (!"ACTIVE".equals(user.getStatus())) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ACCOUNT_INACTIVE", "Account is not active");
        }
        if (user.getLockedUntil() != null && user.getLockedUntil().isAfter(now)) {
            long retryAfter = Math.max(1, Duration.between(now, user.getLockedUntil()).getSeconds());
            throw new DomainException(
                    HttpStatus.LOCKED,
                    "AUTH_LOCKED",
                    "Account temporarily locked",
                    Map.of("retryAfterSeconds", retryAfter)
            );
        }

        String candidate = user.getRole() == Role.SENIOR
                ? DigitNormalizer.toAsciiDigits(req.secret().trim())
                : req.secret();
        if (!passwordEncoder.matches(candidate, user.getSecretHash())) {
            int attempts = user.getFailedLoginAttempts() + 1;
            user.setFailedLoginAttempts((short) attempts);
            user.setUpdatedAt(now);
            if (attempts >= 5) {
                Duration lockDuration = switch (attempts) {
                    case 5 -> Duration.ofMinutes(1);
                    case 6 -> Duration.ofMinutes(5);
                    case 7 -> Duration.ofMinutes(15);
                    default -> Duration.ofMinutes(60);
                };
                user.setLockedUntil(now.plus(lockDuration));
                userRepository.saveAndFlush(user);
                throw new DomainException(
                        HttpStatus.LOCKED,
                        "AUTH_LOCKED",
                        "Account temporarily locked after failed attempts",
                        Map.of("retryAfterSeconds", lockDuration.getSeconds())
                );
            }
            userRepository.saveAndFlush(user);
            throw new DomainException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Invalid credentials");
        }

        if (user.getRole() == Role.PROCHE && !user.isEmailVerified()) {
            throw new DomainException(HttpStatus.FORBIDDEN, "EMAIL_NOT_VERIFIED", "Please verify your email");
        }

        user.setFailedLoginAttempts((short) 0);
        user.setLockedUntil(null);
        user.setUpdatedAt(now);
        return issueTokenPair(user, UUID.randomUUID(), now);
    }

    @Transactional(noRollbackFor = DomainException.class)
    IdentityDtos.AuthTokensResponse refresh(IdentityDtos.RefreshRequest req) {
        Instant now = timeProvider.now();
        String hash = HashUtil.sha256Hex(req.refreshToken().trim());
        RefreshTokenEntity existing = refreshTokenRepository.findByTokenHash(hash)
                .orElseThrow(() -> new DomainException(HttpStatus.UNAUTHORIZED, "INVALID_REFRESH_TOKEN", "Invalid token"));

        if (existing.getRevokedAt() != null) {
            refreshTokenRepository.revokeFamily(existing.getTokenFamilyId(), now);
            throw new DomainException(HttpStatus.UNAUTHORIZED, "TOKEN_REUSE_DETECTED", "Token reuse detected");
        }
        if (existing.getExpiresAt().isBefore(now)) {
            existing.setRevokedAt(now);
            throw new DomainException(HttpStatus.UNAUTHORIZED, "REFRESH_TOKEN_EXPIRED", "Token expired");
        }

        UserEntity user = userRepository.findById(existing.getUserId())
                .filter(u -> "ACTIVE".equals(u.getStatus()))
                .orElseThrow(() -> new DomainException(HttpStatus.UNAUTHORIZED, "ACCOUNT_INACTIVE", "Account inactive"));

        existing.setRevokedAt(now);
        return issueTokenPair(user, existing.getTokenFamilyId(), now);
    }

    @Transactional
    void logout(UUID userId, String refreshToken) {
        Instant now = timeProvider.now();
        if (refreshToken != null && !refreshToken.isBlank()) {
            refreshTokenRepository.findByTokenHash(HashUtil.sha256Hex(refreshToken.trim()))
                    .filter(t -> t.getUserId().equals(userId))
                    .ifPresent(t -> refreshTokenRepository.revokeFamily(t.getTokenFamilyId(), now));
        } else {
            refreshTokenRepository.revokeAllForUser(userId, now);
        }
    }

    @Transactional(readOnly = true)
    IdentityDtos.UserProfileResponse getProfile(UUID userId) {
        return IdentityDtos.UserProfileResponse.from(loadActiveUser(userId));
    }

    @Transactional
    IdentityDtos.UserProfileResponse updateProfile(UUID userId, IdentityDtos.UpdateProfileRequest req) {
        UserEntity user = loadActiveUser(userId);
        if (req.fullName() != null && !req.fullName().isBlank()) user.setFullName(req.fullName().trim());
        if (req.birthYear() != null) user.setBirthYear(req.birthYear());
        if (req.relationshipLabel() != null) user.setRelationshipLabel(req.relationshipLabel().trim());
        if (req.emergencyContactPhone() != null) {
            user.setEmergencyContactPhone(DigitNormalizer.toAsciiDigits(req.emergencyContactPhone().trim()));
        }
        if (req.preferredLocale() != null) user.setPreferredLocale(normalizeLocale(req.preferredLocale(), user.getPreferredLocale()));
        if (req.fontScale() != null) user.setFontScale(clampFontScale(req.fontScale()));
        if (req.themeMode() != null) {
            String theme = req.themeMode().toUpperCase();
            if (!THEMES.contains(theme)) {
                throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_THEME", "Unsupported themeMode");
            }
            user.setThemeMode(theme);
        }
        if (req.timezone() != null && !req.timezone().isBlank()) user.setTimezone(req.timezone().trim());
        user.setUpdatedAt(timeProvider.now());
        return IdentityDtos.UserProfileResponse.from(user);
    }

    @Transactional
    IdentityDtos.UserProfileResponse acceptDisclaimer(UUID userId) {
        UserEntity user = loadActiveUser(userId);
        Instant now = timeProvider.now();
        if (user.getDisclaimerAcceptedAt() == null) {
            user.setDisclaimerAcceptedAt(now);
            user.setUpdatedAt(now);
        }
        return IdentityDtos.UserProfileResponse.from(user);
    }

    @Transactional(readOnly = true)
    Map<String, Object> exportUserData(UUID userId) {
        UserEntity user = loadActiveUser(userId);
        if (user.getRole() == Role.ADMIN) {
            throw new DomainException(
                    HttpStatus.FORBIDDEN,
                    "ADMIN_PERSONAL_DATA_BLINDNESS",
                    "Technical ADMIN accounts have zero personal data export"
            );
        }
        Map<String, Object> archive = new LinkedHashMap<>();
        archive.put("lawReference", "CNDP 09-08");
        archive.put("exportedAtUtc", timeProvider.now().toString());
        archive.put("profile", IdentityDtos.UserProfileResponse.from(user));
        return archive;
    }

    @Transactional
    void deleteAndAnonymize(UUID userId, String confirmationSecret) {
        UserEntity user = loadActiveUser(userId);
        String candidate = user.getRole() == Role.SENIOR
                ? DigitNormalizer.toAsciiDigits(confirmationSecret.trim())
                : confirmationSecret;
        if (!passwordEncoder.matches(candidate, user.getSecretHash())) {
            throw new DomainException(HttpStatus.FORBIDDEN, "INVALID_CONFIRMATION_SECRET", "Invalid confirmation secret");
        }
        Instant now = timeProvider.now();
        user.setFullName("Utilisateur supprimé");
        user.setPhone(null);
        user.setEmail(null);
        user.setEmergencyContactPhone(null);
        user.setRelationshipLabel(null);
        user.setBirthYear(null);
        user.setStatus("ANONYMIZED");
        user.setTokenVersion(user.getTokenVersion() + 1);
        user.setUpdatedAt(now);
        refreshTokenRepository.revokeAllForUser(userId, now);
        eventPublisher.publishEvent(new UserAccountAnonymizedEvent(userId, now));
    }

    private IdentityDtos.AuthTokensResponse issueTokenPair(UserEntity user, UUID familyId, Instant now) {
        String access = jwtTokenService.createAccessToken(user);
        String rawRefresh = HashUtil.randomUrlToken();
        RefreshTokenEntity entity = new RefreshTokenEntity();
        entity.setId(UUID.randomUUID());
        entity.setUserId(user.getId());
        entity.setTokenFamilyId(familyId);
        entity.setTokenHash(HashUtil.sha256Hex(rawRefresh));
        entity.setExpiresAt(now.plus(JwtTokenService.REFRESH_TTL));
        entity.setCreatedAt(now);
        refreshTokenRepository.save(entity);
        return new IdentityDtos.AuthTokensResponse(access, rawRefresh, IdentityDtos.UserProfileResponse.from(user));
    }

    private UserEntity loadActiveUser(UUID userId) {
        return userRepository.findById(userId)
                .filter(u -> "ACTIVE".equals(u.getStatus()))
                .orElseThrow(() -> new DomainException(HttpStatus.UNAUTHORIZED, "ACCOUNT_INACTIVE", "Account not active"));
    }

    private String normalizeLocale(String locale, String fallback) {
        if (locale == null || locale.isBlank()) return fallback;
        String trimmed = locale.trim();
        if (!LOCALES.contains(trimmed)) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_LOCALE", "Supported locales: fr, ar, ar_MA");
        }
        return trimmed;
    }

    private BigDecimal clampFontScale(BigDecimal scale) {
        if (scale == null) return new BigDecimal("1.15");
        if (scale.compareTo(new BigDecimal("1.00")) < 0) return new BigDecimal("1.00");
        if (scale.compareTo(new BigDecimal("2.00")) > 0) return new BigDecimal("2.00");
        return scale;
    }
}
