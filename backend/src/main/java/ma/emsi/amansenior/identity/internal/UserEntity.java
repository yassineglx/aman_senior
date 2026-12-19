package ma.emsi.amansenior.identity.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import ma.emsi.amansenior.shared.Role;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "users")
class UserEntity {

    @Id
    private UUID id;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private Role role;

    @Column(name = "full_name", nullable = false, length = 120)
    private String fullName;

    @Column(length = 24, unique = true)
    private String phone;

    @Column(length = 160, unique = true)
    private String email;

    @Column(name = "email_verified", nullable = false)
    private boolean emailVerified;

    @Column(name = "email_verification_code_hash", length = 64)
    private String emailVerificationCodeHash;

    @Column(name = "email_verification_expires_at")
    private Instant emailVerificationExpiresAt;

    @Column(name = "secret_hash", nullable = false, length = 255)
    private String secretHash;

    @Column(name = "birth_year")
    private Short birthYear;

    @Column(name = "relationship_label", length = 64)
    private String relationshipLabel;

    @Column(name = "emergency_contact_phone", length = 24)
    private String emergencyContactPhone;

    @Column(name = "preferred_locale", nullable = false, length = 10)
    private String preferredLocale = "fr";

    @Column(name = "font_scale", nullable = false, precision = 3, scale = 2)
    private BigDecimal fontScale = new BigDecimal("1.15");

    @Column(name = "theme_mode", nullable = false, length = 20)
    private String themeMode = "LIGHT";

    @Column(nullable = false, length = 64)
    private String timezone = "Africa/Casablanca";

    @Column(name = "disclaimer_accepted_at")
    private Instant disclaimerAcceptedAt;

    @Column(name = "cndp_consent_accepted_at", nullable = false)
    private Instant cndpConsentAcceptedAt;

    @Column(name = "failed_login_attempts", nullable = false)
    private short failedLoginAttempts;

    @Column(name = "locked_until")
    private Instant lockedUntil;

    @Column(name = "token_version", nullable = false)
    private long tokenVersion;

    @Column(nullable = false, length = 20)
    private String status = "ACTIVE";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected UserEntity() {
    }

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    Role getRole() { return role; }
    void setRole(Role role) { this.role = role; }
    String getFullName() { return fullName; }
    void setFullName(String fullName) { this.fullName = fullName; }
    String getPhone() { return phone; }
    void setPhone(String phone) { this.phone = phone; }
    String getEmail() { return email; }
    void setEmail(String email) { this.email = email; }
    boolean isEmailVerified() { return emailVerified; }
    void setEmailVerified(boolean emailVerified) { this.emailVerified = emailVerified; }
    String getEmailVerificationCodeHash() { return emailVerificationCodeHash; }
    void setEmailVerificationCodeHash(String hash) { this.emailVerificationCodeHash = hash; }
    Instant getEmailVerificationExpiresAt() { return emailVerificationExpiresAt; }
    void setEmailVerificationExpiresAt(Instant expiresAt) { this.emailVerificationExpiresAt = expiresAt; }
    String getSecretHash() { return secretHash; }
    void setSecretHash(String secretHash) { this.secretHash = secretHash; }
    Short getBirthYear() { return birthYear; }
    void setBirthYear(Short birthYear) { this.birthYear = birthYear; }
    String getRelationshipLabel() { return relationshipLabel; }
    void setRelationshipLabel(String relationshipLabel) { this.relationshipLabel = relationshipLabel; }
    String getEmergencyContactPhone() { return emergencyContactPhone; }
    void setEmergencyContactPhone(String emergencyContactPhone) { this.emergencyContactPhone = emergencyContactPhone; }
    String getPreferredLocale() { return preferredLocale; }
    void setPreferredLocale(String preferredLocale) { this.preferredLocale = preferredLocale; }
    BigDecimal getFontScale() { return fontScale; }
    void setFontScale(BigDecimal fontScale) { this.fontScale = fontScale; }
    String getThemeMode() { return themeMode; }
    void setThemeMode(String themeMode) { this.themeMode = themeMode; }
    String getTimezone() { return timezone; }
    void setTimezone(String timezone) { this.timezone = timezone; }
    Instant getDisclaimerAcceptedAt() { return disclaimerAcceptedAt; }
    void setDisclaimerAcceptedAt(Instant disclaimerAcceptedAt) { this.disclaimerAcceptedAt = disclaimerAcceptedAt; }
    Instant getCndpConsentAcceptedAt() { return cndpConsentAcceptedAt; }
    void setCndpConsentAcceptedAt(Instant cndpConsentAcceptedAt) { this.cndpConsentAcceptedAt = cndpConsentAcceptedAt; }
    short getFailedLoginAttempts() { return failedLoginAttempts; }
    void setFailedLoginAttempts(short failedLoginAttempts) { this.failedLoginAttempts = failedLoginAttempts; }
    Instant getLockedUntil() { return lockedUntil; }
    void setLockedUntil(Instant lockedUntil) { this.lockedUntil = lockedUntil; }
    long getTokenVersion() { return tokenVersion; }
    void setTokenVersion(long tokenVersion) { this.tokenVersion = tokenVersion; }
    String getStatus() { return status; }
    void setStatus(String status) { this.status = status; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
