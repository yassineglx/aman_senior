package ma.emsi.amansenior.wellbeing.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalTime;
import java.util.UUID;

@Entity
@Table(name = "wellbeing_settings")
class WellbeingSettingsEntity {
    @Id
    @Column(name = "senior_id")
    private UUID seniorId;

    @Column(name = "window_start_time", nullable = false)
    private LocalTime windowStartTime = LocalTime.of(6, 0);

    @Column(name = "deadline_time", nullable = false)
    private LocalTime deadlineTime = LocalTime.of(11, 0);

    @Column(name = "grace_minutes", nullable = false)
    private short graceMinutes = 30;

    @Column(name = "escalation_step_minutes", nullable = false)
    private short escalationStepMinutes = 20;

    @Column(name = "pause_start")
    private Instant pauseStart;

    @Column(name = "pause_end")
    private Instant pauseEnd;

    @Column(name = "pause_reason", length = 120)
    private String pauseReason;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected WellbeingSettingsEntity() {}

    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    LocalTime getWindowStartTime() { return windowStartTime; }
    void setWindowStartTime(LocalTime t) { this.windowStartTime = t; }
    LocalTime getDeadlineTime() { return deadlineTime; }
    void setDeadlineTime(LocalTime t) { this.deadlineTime = t; }
    short getGraceMinutes() { return graceMinutes; }
    void setGraceMinutes(short g) { this.graceMinutes = g; }
    short getEscalationStepMinutes() { return escalationStepMinutes; }
    void setEscalationStepMinutes(short s) { this.escalationStepMinutes = s; }
    Instant getPauseStart() { return pauseStart; }
    void setPauseStart(Instant t) { this.pauseStart = t; }
    Instant getPauseEnd() { return pauseEnd; }
    void setPauseEnd(Instant t) { this.pauseEnd = t; }
    String getPauseReason() { return pauseReason; }
    void setPauseReason(String r) { this.pauseReason = r; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant t) { this.updatedAt = t; }
}
