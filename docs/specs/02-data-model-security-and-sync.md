# Spec 02 — Data Model, Security, Privacy & Offline Sync Protocol

## 1. Relational Schema (PostgreSQL 16 + Flyway)

All timestamps use `TIMESTAMPTZ` stored in **UTC** (`RG-7`). All primary keys are `UUID` (UUIDv7 preferred for B-tree locality). Sensitive clinical-adjacent text columns marked **`[AES-GCM]`** are encrypted at rest via `SensitiveStringConverter` (`AES-256-GCM`, Base64 payload `v1:<iv>:<ciphertext+tag>`).

### 1.1 Identity & Access Tables (`identity` module)

1. **`users`**
   - `id UUID PK`
   - `role VARCHAR(16) NOT NULL CHECK (role IN ('SENIOR', 'PROCHE', 'ADMIN'))`
   - `full_name VARCHAR(120) NOT NULL`
   - `phone VARCHAR(24) UNIQUE` (required for `SENIOR`, optional/unique for `PROCHE`)
   - `email VARCHAR(160) UNIQUE` (optional for `SENIOR`, supported for `PROCHE` & `ADMIN`)
   - `email_verified BOOLEAN NOT NULL DEFAULT FALSE`
   - `secret_hash VARCHAR(255) NOT NULL` (Argon2id hash of password for `PROCHE`/`ADMIN`, or 4–6 digit PIN for `SENIOR`)
   - `birth_year SMALLINT` (`SENIOR`)
   - `relationship_label VARCHAR(64)` (`PROCHE`, e.g., `Fils`, `Fille`, `Épouse`)
   - `emergency_contact_phone VARCHAR(24)` (`SENIOR`)
   - `preferred_locale VARCHAR(10) NOT NULL DEFAULT 'fr' CHECK (preferred_locale IN ('fr', 'ar', 'ar_MA'))`
   - `font_scale NUMERIC(3,2) NOT NULL DEFAULT 1.15 CHECK (font_scale BETWEEN 1.00 AND 2.00)`
   - `theme_mode VARCHAR(20) NOT NULL DEFAULT 'LIGHT' CHECK (theme_mode IN ('LIGHT', 'DARK', 'HIGH_CONTRAST'))`
   - `timezone VARCHAR(64) NOT NULL DEFAULT 'Africa/Casablanca'`
   - `disclaimer_accepted_at TIMESTAMPTZ` (`Section 3.4`)
   - `cndp_consent_accepted_at TIMESTAMPTZ NOT NULL` (`RF-1.6`)
   - `failed_login_attempts SMALLINT NOT NULL DEFAULT 0`
   - `locked_until TIMESTAMPTZ`
   - `status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'BLOCKED', 'ANONYMIZED'))`
   - `created_at TIMESTAMPTZ NOT NULL`, `updated_at TIMESTAMPTZ NOT NULL`

2. **`refresh_tokens`**
   - `id UUID PK`, `user_id UUID NOT NULL FK -> users(id) ON DELETE CASCADE`
   - `token_family_id UUID NOT NULL` (detects replay of rotated refresh tokens!)
   - `token_hash CHAR(64) NOT NULL UNIQUE` (SHA-256)
   - `expires_at TIMESTAMPTZ NOT NULL`, `revoked_at TIMESTAMPTZ`, `created_at TIMESTAMPTZ NOT NULL`

3. **`invitations`** (`RF-1.1`, `RF-1.3`, `RG-2`)
   - `id UUID PK`
   - `senior_id UUID NULL FK -> users(id)` (populated when `SENIOR` creates invite; `NULL` until claimed when `PROCHE` creates an assisted onboarding or pairing invite)
   - `initiated_by_user_id UUID NOT NULL FK -> users(id)`
   - `code_hash CHAR(64) NOT NULL UNIQUE` (SHA-256 of normalized 8-char uppercase alphanumeric code excluding ambiguous `0/O/1/I`)
   - `prefill_senior_json JSONB` (optional `{ fullName, phone, birthYear, preferredLocale }` provided by caregiver for 4-step QR senior onboarding)
   - `claimed_by_user_id UUID FK -> users(id)`
   - `expires_at TIMESTAMPTZ NOT NULL` (`created_at + 24 hours`)
   - `used_at TIMESTAMPTZ`, `created_at TIMESTAMPTZ NOT NULL`

4. **`care_links`** (`Section 4.2`, `RG-1`, `RG-2`, `RG-6`)
   - `id UUID PK`
   - `senior_id UUID NOT NULL FK -> users(id)`
   - `caregiver_id UUID NOT NULL FK -> users(id)`
   - `status VARCHAR(16) NOT NULL CHECK (status IN ('EN_ATTENTE', 'ACTIF', 'REVOQUE'))`
   - `can_view_checkins BOOLEAN NOT NULL DEFAULT FALSE`
   - `can_view_medications BOOLEAN NOT NULL DEFAULT FALSE`
   - `can_view_appointments BOOLEAN NOT NULL DEFAULT FALSE`
   - `can_edit_reminders BOOLEAN NOT NULL DEFAULT FALSE`
   - `receives_absence_alerts BOOLEAN NOT NULL DEFAULT FALSE`
   - `receives_missed_dose_alerts BOOLEAN NOT NULL DEFAULT FALSE`
   - `receives_help_requests BOOLEAN NOT NULL DEFAULT FALSE`
   - `escalation_rank SMALLINT NOT NULL DEFAULT 1 CHECK (escalation_rank BETWEEN 1 AND 5)`
   - `CONSTRAINT chk_missed_dose_requires_med_view CHECK (NOT receives_missed_dose_alerts OR can_view_medications)` (`RG-1` zero medication leak!)
   - `created_at TIMESTAMPTZ NOT NULL`, `activated_at TIMESTAMPTZ`, `revoked_at TIMESTAMPTZ`, `updated_at TIMESTAMPTZ NOT NULL`
   - **Partial Unique Index:** `CREATE UNIQUE INDEX uq_active_pending_care_link ON care_links (senior_id, caregiver_id) WHERE status IN ('EN_ATTENTE', 'ACTIF');`
   - **Service & Trigger Invariant (`RG-2`):** Count of `status = 'ACTIF'` rows for any `senior_id` MUST NOT exceed `5`.

5. **`pin_reset_requests`** (`RF-1.5`)
   - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
   - `pending_pin_hash VARCHAR(255) NOT NULL` (Argon2id)
   - `approved_by_caregiver_id UUID FK -> users(id)`
   - `expires_at TIMESTAMPTZ NOT NULL` (`+15 minutes`), `completed_at TIMESTAMPTZ`, `created_at TIMESTAMPTZ NOT NULL`

### 1.2 Schedule & Conflict Revision Tables (`schedule` module)

6. **`medications`** (`RF-2.1`, `RF-2.7`)
   - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
   - `name_enc TEXT NOT NULL` **`[AES-GCM]`**
   - `dosage_note_enc TEXT` **`[AES-GCM]`**
   - `optional_note_enc TEXT` **`[AES-GCM]`**
   - `form_icon_key VARCHAR(24) NOT NULL DEFAULT 'TABLET_ROUND' CHECK (form_icon_key IN ('TABLET_ROUND', 'PILL_OVAL', 'CAPSULE', 'INHALER', 'DROPS', 'INJECTION', 'PATCH'))` (gentle visual pill/device shape icon per `docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png`)
   - `frequency_type VARCHAR(20) NOT NULL CHECK (frequency_type IN ('DAILY', 'SPECIFIC_DAYS', 'INTERVAL_HOURS'))`
   - `days_of_week VARCHAR(32)` (CSV ISO days `1..7` when `SPECIFIC_DAYS`)
   - `interval_hours SMALLINT` (when `INTERVAL_HOURS`)
   - `times_of_day JSONB NOT NULL` (e.g., `["08:00", "20:00"]` in senior's local time)
   - `start_date DATE NOT NULL`, `end_date DATE`
   - `grace_minutes SMALLINT NOT NULL DEFAULT 60`
   - `snooze_minutes SMALLINT NOT NULL DEFAULT 10` (`RF-2.7`)
   - `ringtone_key VARCHAR(32) NOT NULL DEFAULT 'classic_bell'` (`RF-2.7`)
   - `notify_caregivers_on_missed BOOLEAN NOT NULL DEFAULT TRUE`
   - `active BOOLEAN NOT NULL DEFAULT TRUE`
   - `last_modified_by_caregiver BOOLEAN NOT NULL DEFAULT FALSE` (`RF-2.1` senior notice flag)
   - `version BIGINT NOT NULL DEFAULT 1`
   - `created_by UUID NOT NULL`, `updated_by UUID NOT NULL`
   - `created_at TIMESTAMPTZ NOT NULL`, `updated_at TIMESTAMPTZ NOT NULL`
   - **Index:** `(senior_id, active, start_date)`

7. **`dose_events`** (`RF-2.4`, `RG-3`)
   - `id UUID PK`
   - `medication_id UUID NOT NULL FK -> medications(id) ON DELETE CASCADE`
   - `senior_id UUID NOT NULL FK -> users(id)`
   - `scheduled_at TIMESTAMPTZ NOT NULL`
   - `status VARCHAR(16) NOT NULL CHECK (status IN ('PLANIFIEE', 'NOTIFIEE', 'PRISE', 'REPORTEE', 'MANQUEE'))`
   - `snooze_count SMALLINT NOT NULL DEFAULT 0 CHECK (snooze_count BETWEEN 0 AND 2)`
   - `snoozed_until TIMESTAMPTZ`
   - `action_at TIMESTAMPTZ`
   - `missed_alert_triggered BOOLEAN NOT NULL DEFAULT FALSE` (`RG-3` idempotency guard)
   - `updated_at TIMESTAMPTZ NOT NULL`
   - **Unique Constraint:** `UNIQUE (medication_id, scheduled_at)` (guarantees offline/online idempotent sync!)
   - **Index:** `(senior_id, scheduled_at DESC, status)`

8. **`appointments`** (`RF-2.2`)
   - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
   - `scheduled_at TIMESTAMPTZ NOT NULL`
   - `location_enc TEXT NOT NULL` **`[AES-GCM]`**
   - `motif_enc TEXT NOT NULL` **`[AES-GCM]`**
   - `remind_offsets_minutes JSONB NOT NULL DEFAULT '[1440, 120]'` (24h and 2h before)
   - `status VARCHAR(16) NOT NULL DEFAULT 'PLANIFIE' CHECK (status IN ('PLANIFIE', 'HONORE', 'ANNULE'))`
   - `last_modified_by_caregiver BOOLEAN NOT NULL DEFAULT FALSE`
   - `version BIGINT NOT NULL DEFAULT 1`
   - `created_by UUID NOT NULL`, `updated_by UUID NOT NULL`
   - `created_at TIMESTAMPTZ NOT NULL`, `updated_at TIMESTAMPTZ NOT NULL`
   - **Index:** `(senior_id, scheduled_at)`

9. **`entity_revisions`** (`RF-2.6`)
   - `id UUID PK`, `senior_id UUID NOT NULL`
   - `entity_type VARCHAR(24) NOT NULL CHECK (entity_type IN ('MEDICATION', 'APPOINTMENT'))`
   - `entity_id UUID NOT NULL`, `version BIGINT NOT NULL`
   - `snapshot_enc TEXT NOT NULL` **`[AES-GCM]`** (encrypted JSON of displaced version)
   - `modified_by UUID NOT NULL`, `conflict_resolved BOOLEAN NOT NULL DEFAULT FALSE`
   - `created_at TIMESTAMPTZ NOT NULL`

### 1.3 Wellbeing, Assistance & Platform Tables (`wellbeing`, `assistance`, `platform`)

10. **`wellbeing_settings`** (`RF-3.1`, `RF-3.4`)
    - `senior_id UUID PK FK -> users(id) ON DELETE CASCADE`
    - `window_start_time TIME NOT NULL DEFAULT '06:00'`
    - `deadline_time TIME NOT NULL DEFAULT '11:00'`
    - `grace_minutes SMALLINT NOT NULL DEFAULT 30`
    - `escalation_step_minutes SMALLINT NOT NULL DEFAULT 20`
    - `pause_start TIMESTAMPTZ`, `pause_end TIMESTAMPTZ`, `pause_reason VARCHAR(120)` (`RF-3.4`)
    - `updated_at TIMESTAMPTZ NOT NULL`

11. **`daily_checkins`** (`RF-3.1`, `RF-3.2`, `RF-3.5`)
    - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
    - `local_date DATE NOT NULL` (computed in senior's timezone)
    - `confirmed_at TIMESTAMPTZ NOT NULL`
    - `mood VARCHAR(16) CHECK (mood IN ('GOOD', 'NEUTRAL', 'TIRED'))` (`RF-3.5` optional 3-icon mood)
    - `source VARCHAR(16) NOT NULL DEFAULT 'BUTTON' CHECK (source IN ('BUTTON', 'VOICE', 'OFFLINE_SYNC'))`
    - **Unique Constraint:** `UNIQUE (senior_id, local_date)`

12. **`alert_cases`** (`RF-3.3`, `RG-4`)
    - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
    - `alert_type VARCHAR(24) NOT NULL CHECK (alert_type IN ('ABSENCE', 'MISSED_DOSE'))`
    - `local_date DATE NOT NULL`
    - `dose_event_id UUID FK -> dose_events(id)` (nullable; populated for `MISSED_DOSE`)
    - `status VARCHAR(20) NOT NULL CHECK (status IN ('OPEN', 'ACKNOWLEDGED', 'RESOLVED'))`
    - `current_escalation_level SMALLINT NOT NULL DEFAULT 1` (`1 = rank 1`, `2 = rank 2`, `3 = all remaining`)
    - `last_escalated_at TIMESTAMPTZ NOT NULL`
    - `acknowledged_by UUID FK -> users(id)`, `acknowledged_at TIMESTAMPTZ`
    - `resolved_by UUID FK -> users(id)`, `resolved_at TIMESTAMPTZ`, `resolution_note VARCHAR(240)`
    - `created_at TIMESTAMPTZ NOT NULL`
    - **Unique Partial Index (`RG-4`):** `CREATE UNIQUE INDEX uq_daily_absence_alert ON alert_cases (senior_id, local_date) WHERE alert_type = 'ABSENCE';`

13. **`assistance_requests`** (`RF-4.2`, `RF-4.3`, `RF-4.4`)
    - `id UUID PK`, `senior_id UUID NOT NULL FK -> users(id)`
    - `category VARCHAR(20) NOT NULL CHECK (category IN ('CALL_ME', 'VISIT_ME', 'GROCERIES', 'OTHER', 'SOS'))`
    - `is_urgent_sos BOOLEAN NOT NULL DEFAULT FALSE`
    - `message_enc TEXT` **`[AES-GCM]`**
    - `target_caregiver_ids JSONB` (null = all `receives_help_requests` caregivers)
    - `status VARCHAR(16) NOT NULL CHECK (status IN ('ENVOYEE', 'VUE', 'ACCEPTEE', 'TERMINEE', 'ANNULEE'))`
    - `accepted_by UUID FK -> users(id)`, `accepted_at TIMESTAMPTZ`
    - `completed_at TIMESTAMPTZ`, `cancelled_at TIMESTAMPTZ`
    - `created_at TIMESTAMPTZ NOT NULL`, `updated_at TIMESTAMPTZ NOT NULL`

14. **`notifications`** (`RF-5.3`, `RF-6.3`, `RG-5`)
    - `id UUID PK`, `recipient_user_id UUID NOT NULL FK -> users(id)`
    - `senior_id UUID FK -> users(id)`
    - `type VARCHAR(32) NOT NULL` (`ABSENCE_ALERT`, `MISSED_DOSE`, `HELP_REQUEST`, `SOS_URGENT`, `SCHEDULE_EDITED`, `CONFLICT_NOTICE`, `PIN_RESET_APPROVAL`, `LINK_INVITATION`)
    - `reference_id UUID` (ID of `alert_case`, `assistance_request`, `medication`, etc.)
    - `safe_push_title VARCHAR(140) NOT NULL` (**`RG-5`: zero medication names or clinical motifs!**)
    - `safe_push_body VARCHAR(240) NOT NULL`
    - `delivery_status VARCHAR(16) NOT NULL CHECK (delivery_status IN ('PENDING', 'SENT', 'DELIVERED', 'READ', 'FAILED'))`
    - `retry_count SMALLINT NOT NULL DEFAULT 0`, `next_retry_at TIMESTAMPTZ`
    - `read_at TIMESTAMPTZ`, `created_at TIMESTAMPTZ NOT NULL`
    - **Index:** `(recipient_user_id, created_at DESC)`

15. **`device_tokens`**, **`outbound_fallback_messages`**, **`audit_logs`** (`RF-6.2`), and **`shedlock`**:
    - `device_tokens`: `(id UUID PK, user_id UUID, fcm_token TEXT UNIQUE, platform VARCHAR(16), last_seen_at TIMESTAMPTZ)`
    - `outbound_fallback_messages`: `(id UUID PK, notification_id UUID FK -> notifications(id), channel VARCHAR(16) CHECK (channel IN ('WHATSAPP', 'SMS', 'EMAIL')), destination VARCHAR(160), safe_body VARCHAR(320), provider_status VARCHAR(20), created_at TIMESTAMPTZ)` (powers zero-secret local inspection of Morocco WhatsApp/SMS/Email alert fallbacks `Section 14`)
    - `audit_logs`: `(id UUID PK, actor_user_id UUID, actor_role VARCHAR(16), senior_id UUID, action VARCHAR(64), target_type VARCHAR(32), target_id UUID, metadata_json JSONB, created_at TIMESTAMPTZ)` — **append-only; never contains clinical/medication plaintext**.
    - `shedlock`: `(name VARCHAR(64) PK, lock_until TIMESTAMPTZ, locked_at TIMESTAMPTZ, locked_by VARCHAR(255))`.

---

## 2. Security, Access Control & CNDP 09-08 Rules

1. **Authentication & Lockout (`RF-1.1`):**
   - Access JWT: `15 minutes` TTL, signed `HMAC-SHA256` (or RSA), claims `sub` (`userId`), `role`, `ver`.
   - Refresh Token: `30 days` TTL, opaque 256-bit random secret stored in `flutter_secure_storage`, rotated on every `/api/v1/auth/refresh`. Presenting an already-rotated token revokes the entire `token_family_id` immediately.
   - Progressive Lockout: After 5 consecutive failed logins, `locked_until` escalates (`5th → +1m`, `6th → +5m`, `7th → +15m`, `8th+ → +60m`).
   - Bucket4j / Spring filter rate-limits `/auth/*`, `/invitations/*`, and `/sos` against brute-force abuse.
2. **Server-Side Permission Enforcement (`RG-1`, `RG-6`, `RF-5.4`):**
   - Every `/seniors/{seniorId}/**` endpoint enforces `IdentityFacade.assertAccess(actorId, actorRole, seniorId, requiredPermission)` inside the service layer (`@PreAuthorize("@careAuth.canAccess(#seniorId, 'CAN_VIEW_MEDICATIONS')")`).
   - Revoking a `CareLink` sets `status = 'REVOQUE'` and `revoked_at = now()`, immediately blocking all reads/writes and cancelling any pending notifications for that caregiver (`RG-6`).
   - `ADMIN` endpoints (`RF-6.1`) are restricted exclusively to `users` status management, aggregate `notifications` delivery counts, `audit_logs` metadata, and Spring Actuator health — **zero SQL queries or endpoints allow `ADMIN` to inspect `medications`, `dose_events`, `appointments`, `daily_checkins`, or `assistance_requests`**.
3. **CNDP Law 09-08 Rights & 12-Month Retention (`Section 7`, `RF-1.6`):**
   - `GET /api/v1/users/me/export` returns a decrypted portable JSON archive of all personal data owned by the authenticated user and logs `USER_DATA_EXPORTED` in `audit_logs`.
   - `DELETE /api/v1/users/me` revokes all tokens and links, purges `medications`, `appointments`, `device_tokens`, and anonymizes `users` (`status='ANONYMIZED'`, `full_name='Utilisateur supprimé'`, `phone=NULL`, `email=NULL`) while preserving non-identifying audit trail integrity.
   - Nightly `@Scheduled` retention job purges/anonymizes historical `dose_events`, `daily_checkins`, `notifications`, and `entity_revisions` older than `12 months` (`365 days`).

---

## 3. Offline Sync & LWW Conflict Resolution Protocol (`RF-2.6`)

1. **Drift Local Tables (`app/`):** Mirrors `medications_local`, `dose_events_local`, `appointments_local`, `daily_checkins_local`, `contacts_local`, plus `outbox_mutations (id, idempotency_key, endpoint, method, payload_json, client_timestamp_utc, status, retry_count)`.
2. **Offline-First Writes:**
   - When the Senior taps `"Pris"`, `"Me rappeler dans 10 min"`, or `"Je vais bien"` offline, Drift updates the local row inside a transaction, updates `LocalAlarmEngine` immediately, and appends an `outbox_mutations` entry with `client_timestamp_utc`.
3. **Sync Replay & Conflict Handling (`POST /api/v1/sync/batch` or REST endpoints with `X-Idempotency-Key`):**
   - On network restoration, `SyncAndStorageEngine` flushes `outbox_mutations` in FIFO order, then pulls server changes via `GET /api/v1/seniors/{id}/sync?since=<lastSyncUtc>`.
   - **Dose & Check-in Idempotency:** Keyed by `(medication_id, scheduled_at)` and `(senior_id, local_date)`; replays are idempotent (`200 OK`) and obey `RG-3` (once `PRISE`, a delayed server tick won't overwrite it with `MANQUEE` if `client_timestamp_utc <= scheduled_at + grace_minutes`).
   - **Schedule Edit Conflicts (`RF-2.6`):** Updates to `medications` or `appointments` carry `expectedVersion` and `clientUpdatedAt`. If `expectedVersion != db.version`:
     - Server archives the losing snapshot into `entity_revisions(conflict_resolved = true)`.
     - The mutation with the newer `updatedAt` wins (**Last-Write-Wins**).
     - Server increments `version`, emits `ScheduleConflictResolvedEvent`, and notifies both Senior and Caregiver while returning the winning state + `conflictDetected: true`.
