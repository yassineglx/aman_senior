-- V301: Schedule module encrypted medications, dose_events state machine & appointments (disjoint V300 range)
CREATE TABLE medications (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    name_enc TEXT NOT NULL,
    dosage_note_enc TEXT,
    optional_note_enc TEXT,
    form_icon_key VARCHAR(24) NOT NULL DEFAULT 'TABLET_ROUND'
        CHECK (form_icon_key IN ('TABLET_ROUND', 'PILL_OVAL', 'CAPSULE', 'INHALER', 'DROPS', 'INJECTION', 'PATCH')),
    frequency_type VARCHAR(20) NOT NULL CHECK (frequency_type IN ('DAILY', 'SPECIFIC_DAYS', 'INTERVAL_HOURS')),
    days_of_week VARCHAR(32),
    interval_hours SMALLINT,
    times_of_day_json TEXT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,
    grace_minutes SMALLINT NOT NULL DEFAULT 60,
    snooze_minutes SMALLINT NOT NULL DEFAULT 10,
    ringtone_key VARCHAR(32) NOT NULL DEFAULT 'classic_bell',
    notify_caregivers_on_missed BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    last_modified_by_caregiver BOOLEAN NOT NULL DEFAULT FALSE,
    version BIGINT NOT NULL DEFAULT 1,
    created_by UUID NOT NULL,
    updated_by UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);
CREATE INDEX idx_medications_senior_active ON medications (senior_id, active, start_date);

CREATE TABLE dose_events (
    id UUID NOT NULL,
    medication_id UUID NOT NULL,
    senior_id UUID NOT NULL,
    scheduled_at TIMESTAMP WITH TIME ZONE NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('PLANIFIEE', 'NOTIFIEE', 'PRISE', 'REPORTEE', 'MANQUEE')),
    snooze_count SMALLINT NOT NULL DEFAULT 0 CHECK (snooze_count >= 0 AND snooze_count <= 2),
    snoozed_until TIMESTAMP WITH TIME ZONE,
    action_at TIMESTAMP WITH TIME ZONE,
    missed_alert_triggered BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_dose_events_med FOREIGN KEY (medication_id) REFERENCES medications (id) ON DELETE CASCADE,
    CONSTRAINT uq_dose_medication_scheduled UNIQUE (medication_id, scheduled_at)
);
CREATE INDEX idx_dose_events_senior_sched ON dose_events (senior_id, scheduled_at, status);

CREATE TABLE appointments (
    id UUID NOT NULL,
    senior_id UUID NOT NULL,
    scheduled_at TIMESTAMP WITH TIME ZONE NOT NULL,
    location_enc TEXT NOT NULL,
    motif_enc TEXT NOT NULL,
    remind_offsets_json TEXT NOT NULL DEFAULT '[1440,120]',
    status VARCHAR(16) NOT NULL DEFAULT 'PLANIFIE' CHECK (status IN ('PLANIFIE', 'HONORE', 'ANNULE')),
    last_modified_by_caregiver BOOLEAN NOT NULL DEFAULT FALSE,
    version BIGINT NOT NULL DEFAULT 1,
    created_by UUID NOT NULL,
    updated_by UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);
CREATE INDEX idx_appointments_senior_sched ON appointments (senior_id, scheduled_at);
