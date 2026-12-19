-- V202: Identity bidirectional invitations & 7-boolean care_links (RG-1, RG-2, RG-6)
CREATE TABLE invitations (
    id UUID NOT NULL,
    senior_id UUID,
    initiated_by_user_id UUID NOT NULL,
    code_hash VARCHAR(64) NOT NULL,
    prefill_senior_json TEXT,
    claimed_by_user_id UUID,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    used_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uq_invitations_code_hash UNIQUE (code_hash),
    CONSTRAINT fk_invitations_senior FOREIGN KEY (senior_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_invitations_initiator FOREIGN KEY (initiated_by_user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE care_links (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    caregiver_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('EN_ATTENTE', 'ACTIF', 'REVOQUE')),
    can_view_checkins BOOLEAN NOT NULL DEFAULT FALSE,
    can_view_medications BOOLEAN NOT NULL DEFAULT FALSE,
    can_view_appointments BOOLEAN NOT NULL DEFAULT FALSE,
    can_edit_reminders BOOLEAN NOT NULL DEFAULT FALSE,
    receives_absence_alerts BOOLEAN NOT NULL DEFAULT FALSE,
    receives_missed_dose_alerts BOOLEAN NOT NULL DEFAULT FALSE,
    receives_help_requests BOOLEAN NOT NULL DEFAULT FALSE,
    escalation_rank SMALLINT NOT NULL DEFAULT 1 CHECK (escalation_rank >= 1 AND escalation_rank <= 5),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    activated_at TIMESTAMP WITH TIME ZONE,
    revoked_at TIMESTAMP WITH TIME ZONE,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_care_links_senior FOREIGN KEY (senior_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_care_links_caregiver FOREIGN KEY (caregiver_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_missed_dose_requires_med_view CHECK (NOT receives_missed_dose_alerts OR can_view_medications)
);

CREATE INDEX idx_care_links_senior_status ON care_links (senior_id, status);
CREATE INDEX idx_care_links_caregiver_status ON care_links (caregiver_id, status);
