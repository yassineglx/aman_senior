package ma.emsi.amansenior.platform.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "audit_logs")
class AuditLogEntity {

    @Id
    private UUID id;

    @Column(name = "actor_user_id")
    private UUID actorUserId;

    @Column(name = "actor_role", length = 16)
    private String actorRole;

    @Column(name = "senior_id")
    private UUID seniorId;

    @Column(nullable = false, length = 64)
    private String action;

    @Column(name = "target_type", length = 32)
    private String targetType;

    @Column(name = "target_id")
    private UUID targetId;

    @Column(name = "metadata_json")
    private String metadataJson;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected AuditLogEntity() {
    }

    AuditLogEntity(
            UUID id,
            UUID actorUserId,
            String actorRole,
            UUID seniorId,
            String action,
            String targetType,
            UUID targetId,
            String metadataJson,
            Instant createdAt
    ) {
        this.id = id;
        this.actorUserId = actorUserId;
        this.actorRole = actorRole;
        this.seniorId = seniorId;
        this.action = action;
        this.targetType = targetType;
        this.targetId = targetId;
        this.metadataJson = metadataJson;
        this.createdAt = createdAt;
    }

    UUID getId() { return id; }
    UUID getActorUserId() { return actorUserId; }
    String getActorRole() { return actorRole; }
    UUID getSeniorId() { return seniorId; }
    String getAction() { return action; }
    String getTargetType() { return targetType; }
    UUID getTargetId() { return targetId; }
    String getMetadataJson() { return metadataJson; }
    Instant getCreatedAt() { return createdAt; }
}
