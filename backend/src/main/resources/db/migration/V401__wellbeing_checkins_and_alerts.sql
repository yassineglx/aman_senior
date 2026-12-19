-- V401: Wellbeing settings, daily check-ins, and absence alert escalation cases (disjoint V400 range)
CREATE TABLE wellbeing_settings (
    senior_id UUID NOT NULL,
    window_start_time TIME NOT NULL DEFAULT '06:00:00',
    deadline_time TIME NOT NULL DEFAULT '11:00:00',
    grace_minutes SMALLINT NOT NULL DEFAULT 30,
    escalation_step_minutes SMALLINT NOT NULL DEFAULT 20,
    pause_start TIMESTAMP WITH TIME ZONE,
    pause_end TIMESTAMP WITH TIME ZONE,
    pause_reason VARCHAR(120),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (senior_id)
);

CREATE TABLE daily_checkins (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    local_date DATE NOT NULL,
    confirmed_at TIMESTAMP WITH TIME ZONE NOT NULL,
    mood VARCHAR(16) CHECK (mood IN ('GOOD', 'NEUTRAL', 'TIRED')),
    source VARCHAR(16) NOT NULL DEFAULT 'BUTTON' CHECK (source IN ('BUTTON', 'VOICE', 'OFFLINE_SYNC')),
    PRIMARY KEY (id),
    CONSTRAINT uq_daily_checkin_senior_date UNIQUE (senior_id, local_date)
);

CREATE TABLE alert_cases (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    alert_type VARCHAR(24) NOT NULL CHECK (alert_type IN ('ABSENCE')),
    local_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('OPEN', 'ACKNOWLEDGED', 'RESOLVED')),
    current_escalation_level SMALLINT NOT NULL DEFAULT 1,
    last_escalated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    acknowledged_by UUID,
    acknowledged_at TIMESTAMP WITH TIME ZONE,
    resolved_by UUID,
    resolved_at TIMESTAMP WITH TIME ZONE,
    resolution_note VARCHAR(240),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uq_absence_alert_senior_date UNIQUE (senior_id, local_date, alert_type)
);
CREATE INDEX idx_alert_cases_status ON alert_cases (status, last_escalated_at);
