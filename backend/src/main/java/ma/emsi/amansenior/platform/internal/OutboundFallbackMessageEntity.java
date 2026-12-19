package ma.emsi.amansenior.platform.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "outbound_fallback_messages")
class OutboundFallbackMessageEntity {
    @Id
    private UUID id;

    @Column(name = "notification_id", nullable = false)
    private UUID notificationId;

    @Column(nullable = false, length = 16)
    private String channel;

    @Column(nullable = false, length = 160)
    private String destination;

    @Column(name = "safe_body", nullable = false, length = 320)
    private String safeBody;

    @Column(name = "provider_status", nullable = false, length = 20)
    private String providerStatus;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected OutboundFallbackMessageEntity() {}

    OutboundFallbackMessageEntity(
            UUID id,
            UUID notificationId,
            String channel,
            String destination,
            String safeBody,
            String providerStatus,
            Instant createdAt
    ) {
        this.id = id;
        this.notificationId = notificationId;
        this.channel = channel;
        this.destination = destination;
        this.safeBody = safeBody;
        this.providerStatus = providerStatus;
        this.createdAt = createdAt;
    }

    UUID getId() { return id; }
    UUID getNotificationId() { return notificationId; }
    String getChannel() { return channel; }
    String getDestination() { return destination; }
    String getSafeBody() { return safeBody; }
    String getProviderStatus() { return providerStatus; }
    Instant getCreatedAt() { return createdAt; }
}
