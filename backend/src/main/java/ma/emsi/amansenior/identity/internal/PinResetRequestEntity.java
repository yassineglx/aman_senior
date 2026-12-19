package ma.emsi.amansenior.identity.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "pin_reset_requests")
class PinResetRequestEntity {

    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "pending_pin_hash", nullable = false)
    private String pendingPinHash;

    @Column(nullable = false)
    private String status = "PENDING";

    @Column(name = "approved_by")
    private UUID approvedBy;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "resolved_at")
    private Instant resolvedAt;

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    String getPendingPinHash() { return pendingPinHash; }
    void setPendingPinHash(String pendingPinHash) { this.pendingPinHash = pendingPinHash; }
    String getStatus() { return status; }
    void setStatus(String status) { this.status = status; }
    UUID getApprovedBy() { return approvedBy; }
    void setApprovedBy(UUID approvedBy) { this.approvedBy = approvedBy; }
    Instant getExpiresAt() { return expiresAt; }
    void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    Instant getResolvedAt() { return resolvedAt; }
    void setResolvedAt(Instant resolvedAt) { this.resolvedAt = resolvedAt; }
}
