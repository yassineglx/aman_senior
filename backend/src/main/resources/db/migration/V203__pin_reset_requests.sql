-- V203: Caregiver-validated Senior PIN reset requests (RF-1.5)
CREATE TABLE pin_reset_requests (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    pending_pin_hash VARCHAR(255) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'EXPIRED', 'REJECTED')),
    approved_by UUID,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    resolved_at TIMESTAMP WITH TIME ZONE,
    PRIMARY KEY (id),
    CONSTRAINT fk_pin_reset_senior FOREIGN KEY (senior_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE INDEX idx_pin_reset_senior_status ON pin_reset_requests (senior_id, status);
