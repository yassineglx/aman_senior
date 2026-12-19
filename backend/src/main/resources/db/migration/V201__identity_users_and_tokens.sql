-- V201: Identity module users & refresh tokens (CNDP 09-08 + Argon2id + progressive lockout)
CREATE TABLE users (
    id UUID NOT NULL,
    role VARCHAR(16) NOT NULL CHECK (role IN ('SENIOR', 'PROCHE', 'ADMIN')),
    full_name VARCHAR(120) NOT NULL,
    phone VARCHAR(24),
    email VARCHAR(160),
    email_verified BOOLEAN NOT NULL DEFAULT FALSE,
    email_verification_code_hash VARCHAR(64),
    email_verification_expires_at TIMESTAMP WITH TIME ZONE,
    secret_hash VARCHAR(255) NOT NULL,
    birth_year SMALLINT,
    relationship_label VARCHAR(64),
    emergency_contact_phone VARCHAR(24),
    preferred_locale VARCHAR(10) NOT NULL DEFAULT 'fr' CHECK (preferred_locale IN ('fr', 'ar', 'ar_MA')),
    font_scale NUMERIC(3, 2) NOT NULL DEFAULT 1.15 CHECK (font_scale >= 1.00 AND font_scale <= 2.00),
    theme_mode VARCHAR(20) NOT NULL DEFAULT 'LIGHT' CHECK (theme_mode IN ('LIGHT', 'DARK', 'HIGH_CONTRAST')),
    timezone VARCHAR(64) NOT NULL DEFAULT 'Africa/Casablanca',
    disclaimer_accepted_at TIMESTAMP WITH TIME ZONE,
    cndp_consent_accepted_at TIMESTAMP WITH TIME ZONE NOT NULL,
    failed_login_attempts SMALLINT NOT NULL DEFAULT 0,
    locked_until TIMESTAMP WITH TIME ZONE,
    token_version BIGINT NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'BLOCKED', 'ANONYMIZED')),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uq_users_phone UNIQUE (phone),
    CONSTRAINT uq_users_email UNIQUE (email)
);

CREATE TABLE refresh_tokens (
    id UUID NOT NULL,
    user_id UUID NOT NULL,
    token_family_id UUID NOT NULL,
    token_hash VARCHAR(64) NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    revoked_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT fk_refresh_tokens_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT uq_refresh_tokens_hash UNIQUE (token_hash)
);

CREATE INDEX idx_refresh_tokens_family ON refresh_tokens (token_family_id);
CREATE INDEX idx_refresh_tokens_user ON refresh_tokens (user_id);
