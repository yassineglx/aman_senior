-- V602: Platform notifications (RG-5 masked), FCM device tokens & Morocco WhatsApp/SMS/Email fallbacks (disjoint V600 range)
CREATE TABLE notifications (
    id UUID NOT NULL,
    recipient_user_id UUID NOT NULL,
    senior_id UUID,
    type VARCHAR(32) NOT NULL,
    reference_id UUID,
    safe_push_title VARCHAR(140) NOT NULL,
    safe_push_body VARCHAR(240) NOT NULL,
    delivery_status VARCHAR(16) NOT NULL CHECK (delivery_status IN ('PENDING', 'SENT', 'DELIVERED', 'READ', 'FAILED')),
    retry_count SMALLINT NOT NULL DEFAULT 0,
    next_retry_at TIMESTAMP WITH TIME ZONE,
    read_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);
CREATE INDEX idx_notifications_recipient ON notifications (recipient_user_id, created_at DESC);

CREATE TABLE device_tokens (
    id UUID NOT NULL,
    user_id UUID NOT NULL,
    fcm_token VARCHAR(512) NOT NULL,
    platform VARCHAR(16) NOT NULL,
    last_seen_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uq_device_tokens_fcm UNIQUE (fcm_token)
);

CREATE TABLE outbound_fallback_messages (
    id UUID NOT NULL,
    notification_id UUID NOT NULL,
    channel VARCHAR(16) NOT NULL CHECK (channel IN ('WHATSAPP', 'SMS', 'EMAIL')),
    destination VARCHAR(160) NOT NULL,
    safe_body VARCHAR(320) NOT NULL,
    provider_status VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_fallback_notification FOREIGN KEY (notification_id) REFERENCES notifications (id) ON DELETE CASCADE
);
