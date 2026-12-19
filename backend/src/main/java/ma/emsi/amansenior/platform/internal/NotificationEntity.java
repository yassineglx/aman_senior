package ma.emsi.amansenior.platform.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "notifications")
class NotificationEntity {
    @Id
    private UUID id;

    @Column(name = "recipient_user_id", nullable = false)
    private UUID recipientUserId;

    @Column(name = "senior_id")
    private UUID seniorId;

    @Column(nullable = false, length = 32)
    private String type;

    @Column(name = "reference_id")
    private UUID referenceId;

    @Column(name = "safe_push_title", nullable = false, length = 140)
    private String safePushTitle;

    @Column(name = "safe_push_body", nullable = false, length = 240)
    private String safePushBody;

    @Column(name = "delivery_status", nullable = false, length = 16)
    private String deliveryStatus;

    @Column(name = "retry_count", nullable = false)
    private short retryCount;

    @Column(name = "next_retry_at")
    private Instant nextRetryAt;

    @Column(name = "read_at")
    private Instant readAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected NotificationEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getRecipientUserId() { return recipientUserId; }
    void setRecipientUserId(UUID u) { this.recipientUserId = u; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID s) { this.seniorId = s; }
    String getType() { return type; }
    void setType(String t) { this.type = t; }
    UUID getReferenceId() { return referenceId; }
    void setReferenceId(UUID r) { this.referenceId = r; }
    String getSafePushTitle() { return safePushTitle; }
    void setSafePushTitle(String t) { this.safePushTitle = t; }
    String getSafePushBody() { return safePushBody; }
    void setSafePushBody(String b) { this.safePushBody = b; }
    String getDeliveryStatus() { return deliveryStatus; }
    void setDeliveryStatus(String s) { this.deliveryStatus = s; }
    short getRetryCount() { return retryCount; }
    void setRetryCount(short r) { this.retryCount = r; }
    Instant getNextRetryAt() { return nextRetryAt; }
    void setNextRetryAt(Instant t) { this.nextRetryAt = t; }
    Instant getReadAt() { return readAt; }
    void setReadAt(Instant t) { this.readAt = t; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant t) { this.createdAt = t; }
}
