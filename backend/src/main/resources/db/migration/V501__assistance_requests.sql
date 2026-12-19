-- V501: Assistance module help requests & urgent SOS (disjoint V500 range)
CREATE TABLE assistance_requests (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    category VARCHAR(20) NOT NULL CHECK (category IN ('CALL_ME', 'VISIT_ME', 'GROCERIES', 'OTHER', 'SOS')),
    is_urgent_sos BOOLEAN NOT NULL DEFAULT FALSE,
    message_enc TEXT,
    status VARCHAR(16) NOT NULL CHECK (status IN ('ENVOYEE', 'VUE', 'ACCEPTEE', 'TERMINEE', 'ANNULEE')),
    accepted_by UUID,
    accepted_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    cancelled_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);
CREATE INDEX idx_assistance_senior_status ON assistance_requests (senior_id, status, created_at DESC);
