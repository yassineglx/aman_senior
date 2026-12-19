package ma.emsi.amansenior.assistance.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import ma.emsi.amansenior.shared.SensitiveStringConverter;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "assistance_requests")
class AssistanceRequestEntity {
    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(nullable = false, length = 20)
    private String category;

    @Column(name = "is_urgent_sos", nullable = false)
    private boolean urgentSos;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "message_enc")
    private String message;

    @Column(nullable = false, length = 16)
    private String status;

    @Column(name = "accepted_by")
    private UUID acceptedBy;

    @Column(name = "accepted_at")
    private Instant acceptedAt;

    @Column(name = "completed_at")
    private Instant completedAt;

    @Column(name = "cancelled_at")
    private Instant cancelledAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected AssistanceRequestEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    String getCategory() { return category; }
    void setCategory(String c) { this.category = c; }
    boolean isUrgentSos() { return urgentSos; }
    void setUrgentSos(boolean u) { this.urgentSos = u; }
    String getMessage() { return message; }
    void setMessage(String m) { this.message = m; }
    String getStatus() { return status; }
    void setStatus(String s) { this.status = s; }
    UUID getAcceptedBy() { return acceptedBy; }
    void setAcceptedBy(UUID u) { this.acceptedBy = u; }
    Instant getAcceptedAt() { return acceptedAt; }
    void setAcceptedAt(Instant t) { this.acceptedAt = t; }
    Instant getCompletedAt() { return completedAt; }
    void setCompletedAt(Instant t) { this.completedAt = t; }
    Instant getCancelledAt() { return cancelledAt; }
    void setCancelledAt(Instant t) { this.cancelledAt = t; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant t) { this.createdAt = t; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant t) { this.updatedAt = t; }
}
