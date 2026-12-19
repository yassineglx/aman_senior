package ma.emsi.amansenior.identity.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "invitations")
class InvitationEntity {

    @Id
    private UUID id;

    @Column(name = "senior_id")
    private UUID seniorId;

    @Column(name = "initiated_by_user_id", nullable = false)
    private UUID initiatedByUserId;

    @Column(name = "code_hash", nullable = false, length = 64, unique = true)
    private String codeHash;

    @Column(name = "prefill_senior_json")
    private String prefillSeniorJson;

    @Column(name = "claimed_by_user_id")
    private UUID claimedByUserId;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "used_at")
    private Instant usedAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected InvitationEntity() {
    }

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    UUID getInitiatedByUserId() { return initiatedByUserId; }
    void setInitiatedByUserId(UUID initiatedByUserId) { this.initiatedByUserId = initiatedByUserId; }
    String getCodeHash() { return codeHash; }
    void setCodeHash(String codeHash) { this.codeHash = codeHash; }
    String getPrefillSeniorJson() { return prefillSeniorJson; }
    void setPrefillSeniorJson(String prefillSeniorJson) { this.prefillSeniorJson = prefillSeniorJson; }
    UUID getClaimedByUserId() { return claimedByUserId; }
    void setClaimedByUserId(UUID claimedByUserId) { this.claimedByUserId = claimedByUserId; }
    Instant getExpiresAt() { return expiresAt; }
    void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    Instant getUsedAt() { return usedAt; }
    void setUsedAt(Instant usedAt) { this.usedAt = usedAt; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
