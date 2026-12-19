package ma.emsi.amansenior.schedule.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "dose_events")
class DoseEventEntity {

    @Id
    private UUID id;

    @Column(name = "medication_id", nullable = false)
    private UUID medicationId;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "scheduled_at", nullable = false)
    private Instant scheduledAt;

    @Column(nullable = false, length = 16)
    private String status;

    @Column(name = "snooze_count", nullable = false)
    private short snoozeCount;

    @Column(name = "snoozed_until")
    private Instant snoozedUntil;

    @Column(name = "action_at")
    private Instant actionAt;

    @Column(name = "missed_alert_triggered", nullable = false)
    private boolean missedAlertTriggered;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected DoseEventEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getMedicationId() { return medicationId; }
    void setMedicationId(UUID medicationId) { this.medicationId = medicationId; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    Instant getScheduledAt() { return scheduledAt; }
    void setScheduledAt(Instant scheduledAt) { this.scheduledAt = scheduledAt; }
    String getStatus() { return status; }
    void setStatus(String status) { this.status = status; }
    short getSnoozeCount() { return snoozeCount; }
    void setSnoozeCount(short snoozeCount) { this.snoozeCount = snoozeCount; }
    Instant getSnoozedUntil() { return snoozedUntil; }
    void setSnoozedUntil(Instant snoozedUntil) { this.snoozedUntil = snoozedUntil; }
    Instant getActionAt() { return actionAt; }
    void setActionAt(Instant actionAt) { this.actionAt = actionAt; }
    boolean isMissedAlertTriggered() { return missedAlertTriggered; }
    void setMissedAlertTriggered(boolean v) { this.missedAlertTriggered = v; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
