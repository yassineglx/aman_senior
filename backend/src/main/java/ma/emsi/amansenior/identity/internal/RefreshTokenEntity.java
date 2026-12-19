package ma.emsi.amansenior.identity.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "refresh_tokens")
class RefreshTokenEntity {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "token_family_id", nullable = false)
    private UUID tokenFamilyId;

    @Column(name = "token_hash", nullable = false, length = 64, unique = true)
    private String tokenHash;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected RefreshTokenEntity() {
    }

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getUserId() { return userId; }
    void setUserId(UUID userId) { this.userId = userId; }
    UUID getTokenFamilyId() { return tokenFamilyId; }
    void setTokenFamilyId(UUID tokenFamilyId) { this.tokenFamilyId = tokenFamilyId; }
    String getTokenHash() { return tokenHash; }
    void setTokenHash(String tokenHash) { this.tokenHash = tokenHash; }
    Instant getExpiresAt() { return expiresAt; }
    void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    Instant getRevokedAt() { return revokedAt; }
    void setRevokedAt(Instant revokedAt) { this.revokedAt = revokedAt; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
