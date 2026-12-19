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
@Table(name = "appointments")
class AppointmentEntity {

    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "scheduled_at", nullable = false)
    private Instant scheduledAt;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "location_enc", nullable = false)
    private String location;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "motif_enc", nullable = false)
    private String motif;

    @Column(name = "remind_offsets_json", nullable = false)
    private String remindOffsetsJson = "[1440,120]";

    @Column(nullable = false, length = 16)
    private String status = "PLANIFIE";

    @Column(name = "last_modified_by_caregiver", nullable = false)
    private boolean lastModifiedByCaregiver;

    @Column(nullable = false)
    private long version = 1;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

    @Column(name = "updated_by", nullable = false)
    private UUID updatedBy;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected AppointmentEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    Instant getScheduledAt() { return scheduledAt; }
    void setScheduledAt(Instant scheduledAt) { this.scheduledAt = scheduledAt; }
    String getLocation() { return location; }
    void setLocation(String location) { this.location = location; }
    String getMotif() { return motif; }
    void setMotif(String motif) { this.motif = motif; }
    String getRemindOffsetsJson() { return remindOffsetsJson; }
    void setRemindOffsetsJson(String remindOffsetsJson) { this.remindOffsetsJson = remindOffsetsJson; }
    String getStatus() { return status; }
    void setStatus(String status) { this.status = status; }
    boolean isLastModifiedByCaregiver() { return lastModifiedByCaregiver; }
    void setLastModifiedByCaregiver(boolean v) { this.lastModifiedByCaregiver = v; }
    long getVersion() { return version; }
    void setVersion(long version) { this.version = version; }
    UUID getCreatedBy() { return createdBy; }
    void setCreatedBy(UUID createdBy) { this.createdBy = createdBy; }
    UUID getUpdatedBy() { return updatedBy; }
    void setUpdatedBy(UUID updatedBy) { this.updatedBy = updatedBy; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
