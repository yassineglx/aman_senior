-- V601: Platform append-only privacy-blind security & consent audit log (RF-6.2)
CREATE TABLE audit_logs (
    id UUID NOT NULL,
    actor_user_id UUID,
    actor_role VARCHAR(16),
    senior_id UUID,
    action VARCHAR(64) NOT NULL,
    target_type VARCHAR(32),
    target_id UUID,
    metadata_json TEXT,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);

CREATE INDEX idx_audit_logs_senior ON audit_logs (senior_id, created_at DESC);
CREATE INDEX idx_audit_logs_action ON audit_logs (action, created_at DESC);
