package ma.emsi.amansenior.wellbeing.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "alert_cases")
class AlertCaseEntity {
    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "alert_type", nullable = false, length = 24)
    private String alertType = "ABSENCE";

    @Column(name = "local_date", nullable = false)
    private LocalDate localDate;

    @Column(nullable = false, length = 20)
    private String status;

    @Column(name = "current_escalation_level", nullable = false)
    private short currentEscalationLevel = 1;

    @Column(name = "last_escalated_at", nullable = false)
    private Instant lastEscalatedAt;

    @Column(name = "acknowledged_by")
    private UUID acknowledgedBy;

    @Column(name = "acknowledged_at")
    private Instant acknowledgedAt;

    @Column(name = "resolved_by")
    private UUID resolvedBy;

    @Column(name = "resolved_at")
    private Instant resolvedAt;

    @Column(name = "resolution_note", length = 240)
    private String resolutionNote;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected AlertCaseEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    String getAlertType() { return alertType; }
    void setAlertType(String t) { this.alertType = t; }
    LocalDate getLocalDate() { return localDate; }
    void setLocalDate(LocalDate d) { this.localDate = d; }
    String getStatus() { return status; }
    void setStatus(String s) { this.status = s; }
    short getCurrentEscalationLevel() { return currentEscalationLevel; }
    void setCurrentEscalationLevel(short l) { this.currentEscalationLevel = l; }
    Instant getLastEscalatedAt() { return lastEscalatedAt; }
    void setLastEscalatedAt(Instant t) { this.lastEscalatedAt = t; }
    UUID getAcknowledgedBy() { return acknowledgedBy; }
    void setAcknowledgedBy(UUID u) { this.acknowledgedBy = u; }
    Instant getAcknowledgedAt() { return acknowledgedAt; }
    void setAcknowledgedAt(Instant t) { this.acknowledgedAt = t; }
    UUID getResolvedBy() { return resolvedBy; }
    void setResolvedBy(UUID u) { this.resolvedBy = u; }
    Instant getResolvedAt() { return resolvedAt; }
    void setResolvedAt(Instant t) { this.resolvedAt = t; }
    String getResolutionNote() { return resolutionNote; }
    void setResolutionNote(String n) { this.resolutionNote = n; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant t) { this.createdAt = t; }
}
