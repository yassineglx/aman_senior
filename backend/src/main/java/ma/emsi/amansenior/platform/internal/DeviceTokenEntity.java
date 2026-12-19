package ma.emsi.amansenior.platform.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "device_tokens")
class DeviceTokenEntity {
    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "fcm_token", nullable = false, length = 512, unique = true)
    private String fcmToken;

    @Column(nullable = false, length = 16)
    private String platform;

    @Column(name = "last_seen_at", nullable = false)
    private Instant lastSeenAt;

    protected DeviceTokenEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getUserId() { return userId; }
    void setUserId(UUID u) { this.userId = u; }
    String getFcmToken() { return fcmToken; }
    void setFcmToken(String t) { this.fcmToken = t; }
    String getPlatform() { return platform; }
    void setPlatform(String p) { this.platform = p; }
    Instant getLastSeenAt() { return lastSeenAt; }
    void setLastSeenAt(Instant t) { this.lastSeenAt = t; }
}
