package ma.emsi.amansenior.identity.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "care_links")
class CareLinkEntity {

    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "caregiver_id", nullable = false)
    private UUID caregiverId;

    @Column(nullable = false, length = 16)
    private String status;

    @Column(name = "can_view_checkins", nullable = false)
    private boolean canViewCheckins;

    @Column(name = "can_view_medications", nullable = false)
    private boolean canViewMedications;

    @Column(name = "can_view_appointments", nullable = false)
    private boolean canViewAppointments;

    @Column(name = "can_edit_reminders", nullable = false)
    private boolean canEditReminders;

    @Column(name = "receives_absence_alerts", nullable = false)
    private boolean receivesAbsenceAlerts;

    @Column(name = "receives_missed_dose_alerts", nullable = false)
    private boolean receivesMissedDoseAlerts;

    @Column(name = "receives_help_requests", nullable = false)
    private boolean receivesHelpRequests;

    @Column(name = "escalation_rank", nullable = false)
    private short escalationRank = 1;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "activated_at")
    private Instant activatedAt;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected CareLinkEntity() {
    }

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    UUID getCaregiverId() { return caregiverId; }
    void setCaregiverId(UUID caregiverId) { this.caregiverId = caregiverId; }
    String getStatus() { return status; }
    void setStatus(String status) { this.status = status; }
    boolean isCanViewCheckins() { return canViewCheckins; }
    void setCanViewCheckins(boolean v) { this.canViewCheckins = v; }
    boolean isCanViewMedications() { return canViewMedications; }
    void setCanViewMedications(boolean v) { this.canViewMedications = v; }
    boolean isCanViewAppointments() { return canViewAppointments; }
    void setCanViewAppointments(boolean v) { this.canViewAppointments = v; }
    boolean isCanEditReminders() { return canEditReminders; }
    void setCanEditReminders(boolean v) { this.canEditReminders = v; }
    boolean isReceivesAbsenceAlerts() { return receivesAbsenceAlerts; }
    void setReceivesAbsenceAlerts(boolean v) { this.receivesAbsenceAlerts = v; }
    boolean isReceivesMissedDoseAlerts() { return receivesMissedDoseAlerts; }
    void setReceivesMissedDoseAlerts(boolean v) { this.receivesMissedDoseAlerts = v; }
    boolean isReceivesHelpRequests() { return receivesHelpRequests; }
    void setReceivesHelpRequests(boolean v) { this.receivesHelpRequests = v; }
    short getEscalationRank() { return escalationRank; }
    void setEscalationRank(short r) { this.escalationRank = r; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant t) { this.createdAt = t; }
    Instant getActivatedAt() { return activatedAt; }
    void setActivatedAt(Instant t) { this.activatedAt = t; }
    Instant getRevokedAt() { return revokedAt; }
    void setRevokedAt(Instant t) { this.revokedAt = t; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant t) { this.updatedAt = t; }
}
