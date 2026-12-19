package ma.emsi.amansenior.schedule.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import ma.emsi.amansenior.shared.SensitiveStringConverter;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "entity_revisions")
class EntityRevisionEntity {

    @Id
    private UUID id;

    @Column(name = "entity_type", nullable = false)
    private String entityType;

    @Column(name = "entity_id", nullable = false)
    private UUID entityId;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(nullable = false)
    private long version;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "snapshot_json_enc", nullable = false)
    private String snapshotJson;

    @Column(name = "displaced_by", nullable = false)
    private UUID displacedBy;

    @Column(nullable = false)
    private String reason;

    @Column(name = "effective_client_updated_at")
    private Instant effectiveClientUpdatedAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    String getEntityType() { return entityType; }
    void setEntityType(String entityType) { this.entityType = entityType; }
    UUID getEntityId() { return entityId; }
    void setEntityId(UUID entityId) { this.entityId = entityId; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    long getVersion() { return version; }
    void setVersion(long version) { this.version = version; }
    String getSnapshotJson() { return snapshotJson; }
    void setSnapshotJson(String snapshotJson) { this.snapshotJson = snapshotJson; }
    UUID getDisplacedBy() { return displacedBy; }
    void setDisplacedBy(UUID displacedBy) { this.displacedBy = displacedBy; }
    String getReason() { return reason; }
    void setReason(String reason) { this.reason = reason; }
    Instant getEffectiveClientUpdatedAt() { return effectiveClientUpdatedAt; }
    void setEffectiveClientUpdatedAt(Instant effectiveClientUpdatedAt) { this.effectiveClientUpdatedAt = effectiveClientUpdatedAt; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
