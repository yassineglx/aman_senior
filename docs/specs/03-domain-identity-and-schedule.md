# Spec 03 — Domain Spec: Identity, Pairing, Permissions & Care Schedule

Covers **Module 1 (`RF-1.1..1.6`)**, **Module 2 (`RF-2.1..2.7`)**, and **Statistics (`RF-5.6`)** under `/api/v1`.

---

## 1. Module 1 — User Management, Pairing & Granular Consent

### 1.1 Registration & Authentication (`RF-1.1`)
- **Caregiver (`PROCHE`) Registration (`POST /api/v1/auth/register/caregiver`):**
  - Input: `{ fullName, email, phone?, password (min 8 chars), relationshipLabel, preferredLocale, cndpConsentAccepted: true }`.
  - Sends verification email containing a 6-digit code / link (captured locally in **Mailpit** `http://localhost:8025`). Verified via `POST /api/v1/auth/verify-email { email, code }`.
- **Senior (`SENIOR`) Registration (`POST /api/v1/auth/register/senior`):**
  - Input: `{ fullName, phone, pin (4..6 digits), birthYear, preferredLocale, fontScale?, emergencyContactPhone?, cndpConsentAccepted: true }`.
  - Also supports **4-Step QR Assisted Onboarding (`POST /api/v1/auth/onboard-via-qr`, `Section 11`)**: Caregiver generates an invitation with optional `prefillSenior`; Senior scans QR on first launch (`GET /api/v1/invitations/preview?code=...` fetches caregiver name + pre-filled senior fields), confirms/edits their name & phone, chooses a 4–6 digit PIN, accepts CNDP consent + legal disclaimer (`Section 3.4`), and submits `POST /api/v1/auth/onboard-via-qr { code, fullName, phone, birthYear?, preferredLocale, pin, cndpConsentAccepted: true, disclaimerAccepted: true }`. Because the senior explicitly accepts the named caregiver on screen during QR onboarding, this atomically creates the `SENIOR` user and an `ACTIF` `care_links` row (enforcing `RG-2` max 5 links, with all 6 boolean permissions `FALSE` by default).
- **Login & Token Lifecycle:**
  - `POST /api/v1/auth/login` accepts either `{ identifier (email|phone), secret (password|pin), roleHint? }`.
  - Returns `{ accessToken (15m JWT), refreshToken (30d rotating), user: UserProfileDto }`.
  - `POST /api/v1/auth/refresh { refreshToken }` rotates the refresh token; token reuse revokes the entire `token_family_id`.
  - `POST /api/v1/auth/logout { refreshToken }` revokes the active refresh token and unregisters the active device token.
  - **Progressive Lockout:** 5 failed attempts lock the account (`1m → 5m → 15m → 60m`), returning HTTP `423 Locked` with `retryAfterSeconds`.

### 1.2 Legal Disclaimer & Profile Management (`Section 3.4`, `RF-1.2`)
- **First-Launch Disclaimer (`POST /api/v1/users/me/accept-disclaimer`):** Sets `disclaimer_accepted_at`. Until accepted, Flutter routes the user to a full-screen localized non-medical / non-emergency notice (also permanently accessible in Settings).
- **Profile (`GET / PUT /api/v1/users/me`):** Updates `fullName`, `birthYear`, `preferredLocale` (`fr` | `ar` | `ar_MA`), `fontScale` (`1.0..2.0`), `themeMode` (`LIGHT` | `DARK` | `HIGH_CONTRAST`), `timezone`, `emergencyContactPhone`, or `relationshipLabel`.

### 1.3 Secure Pairing (`RF-1.3`, `RG-2`)
- **Step 1 — Generate Single-Use Invite (`POST /api/v1/invitations`):**
  - Callable by `SENIOR` (`senior_id = actorId`, creates code for a caregiver to enter/scan) or by `PROCHE` (`senior_id = NULL`, optional `prefillSenior: { fullName, phone, birthYear, preferredLocale }` for a senior to scan/enter).
  - Returns `{ invitationId, code: "ABCD-EFGH" (8 uppercase chars, no 0/O/1/I), qrPayload: "amansenior://pair?code=ABCDEFGH", expiresAt (+24h) }`. Plaintext code is never persisted (only SHA-256 `code_hash`).
- **Step 2 — Claim Invite (`POST /api/v1/invitations/accept { code }`):**
  - Marks invitation `used_at = now()` (single-use; expired or reused codes fail with `410 Gone`).
  - **If initiated by `SENIOR` and claimed by `PROCHE`:** Creates `care_links(status = 'EN_ATTENTE')` with **all 7 boolean permissions set to `FALSE`** and `escalation_rank = nextAvailableRank (1..5)`; senior must complete Step 3.
  - **If initiated by `PROCHE` and claimed by an already-authenticated `SENIOR`:** The senior screen displays `"Accepter de vous lier avec [Nom du Proche] ?"` before calling `/invitations/accept`, immediately creating `care_links(status = 'ACTIF')` (checking `RG-2` max 5 active caregivers, all 7 boolean permissions `FALSE`).
- **Step 3 — Mutual Senior Confirmation (`POST /api/v1/links/{linkId}/confirm { accept: true|false }`):**
  - **Only the `SENIOR`** can confirm a `EN_ATTENTE` link (`accept: true → status = 'ACTIF'`) or reject (`accept: false → status = 'REVOQUE'`).
  - Enforces **`RG-2`**: If the senior already has `5` `ACTIF` links, returns `409 Conflict` (`MAX_CAREGIVERS_REACHED`).

### 1.4 Granular Permission Matrix & Instant Revocation (`RF-1.4`, `RG-1`, `RG-6`)
- `GET /api/v1/links` returns linked caregivers (for `SENIOR`) or linked seniors + granted permissions (for `PROCHE`, supporting multi-senior `RF-5.5`).
- `PUT /api/v1/links/{linkId}/permissions` (**`SENIOR` only**):
  - Updates `{ canViewCheckins, canViewMedications, canViewAppointments, canEditReminders, receivesAbsenceAlerts, receivesMissedDoseAlerts, receivesHelpRequests, escalationRank (1..5) }`. Setting `canViewMedications = false` automatically forces `receivesMissedDoseAlerts = false` (`RG-1`).
  - Records `CARE_LINK_PERMISSIONS_UPDATED` in `audit_logs` with before/after flags (`RF-6.2`).
- `DELETE /api/v1/links/{linkId}` (**`SENIOR` or linked `PROCHE`**):
  - Transitions link to `REVOQUE` immediately (`RG-6`), emits `CareLinkChangedEvent`, halts all future notifications to that caregiver, and keeps past records visible to the senior alone.

### 1.5 Caregiver-Validated PIN Recovery (`RF-1.5` — Priority S)
1. Senior taps *"Code PIN oublié"* → `POST /api/v1/auth/pin-reset/request { phone, newPin }`.
2. If the senior has `≥ 1` `ACTIF` caregiver link, server stores Argon2id `pending_pin_hash` (15m expiry) and notifies active caregivers (`PIN_RESET_APPROVAL`).
3. Any active linked caregiver confirms via `POST /api/v1/auth/pin-reset/{requestId}/approve` after verifying with the senior by phone/in person.
4. Server swaps `users.secret_hash`, revokes existing senior refresh tokens, logs `SENIOR_PIN_RESET_APPROVED` in `audit_logs`, and notifies the senior screen.

### 1.6 CNDP Data Portability & Erasure (`RF-1.6`)
- `GET /api/v1/users/me/export` → Downloads full JSON export of user profile, links, decrypted medications/appointments, check-ins, and audit entries involving the user.
- `DELETE /api/v1/users/me` → Requires explicit confirmation token/secret; revokes all sessions/links, deletes sensitive clinical schedules, and anonymizes user identity (`status = 'ANONYMIZED'`).

---

## 2. Module 2 — Medications, Dose State Machine, Appointments & Conflicts

### 2.1 Medications & Recurrence Rules (`RF-2.1`, `RF-2.7`)
- **Endpoints:**
  - `GET /api/v1/seniors/{seniorId}/medications` (`SENIOR` self, or `PROCHE` with `can_view_medications`)
  - `POST /api/v1/seniors/{seniorId}/medications` (`SENIOR` self, or `PROCHE` with `can_edit_reminders`)
  - `PUT /api/v1/medications/{medicationId}` (`SENIOR` self, or `PROCHE` with `can_edit_reminders`)
  - `DELETE /api/v1/medications/{medicationId}` (soft-deactivates `active = false` so past `dose_events` history remains intact)
- **Payload Fields:** `name`, `dosageNote`, `optionalNote`, `formIconKey` (`TABLET_ROUND` | `PILL_OVAL` | `CAPSULE` | `INHALER` | `DROPS` | `INJECTION` | `PATCH`), `frequencyType` (`DAILY` | `SPECIFIC_DAYS` | `INTERVAL_HOURS`), `daysOfWeek` (`[1..7]`), `intervalHours` (`4, 6, 8, 12`), `timesOfDay` (`["08:00", "20:00"]`), `startDate`, `endDate?`, `graceMinutes` (default `60`), `snoozeMinutes` (default `10`, customizable `5/10/15` per `RF-2.7`), `ringtoneKey` (`RF-2.7`), `notifyCaregiversOnMissed` (bool), `expectedVersion`, `clientUpdatedAt`.
- **Caregiver Modification Notice (`RF-2.1`):** Whenever actor is `PROCHE`, `last_modified_by_caregiver = true` and a `SCHEDULE_EDITED` notice banner is pushed/shown on the senior's home screen (`"Modifié par [Nom du proche]"`).

### 2.2 `DoseEvent` State Machine (`RF-2.3`, `RF-2.4`, `RG-3`)

```text
PLANIFIEE ──(local alarm fires)──► NOTIFIEE
    │                                  │
    ├──(confirm taken)─────────────────┼──► PRISE (terminal)
    │                                  │
    │                     (snooze, count < 2)
    │                                  ▼
    │                              REPORTEE ──(re-notifies after snoozeMinutes; max 2 reports)
    │                                  │
    └──(scheduled_at + graceMinutes elapsed without PRISE)──► MANQUEE (once only, RG-3)
```

- **Materialization:** Server materializes a rolling 7-day window of `dose_events` on medication create/edit and via a daily maintenance job; Flutter's `SyncAndStorageEngine` computes the exact same `(medication_id, scheduled_at_utc)` slots locally when offline.
- **Endpoints:**
  - `POST /api/v1/doses/taken` (accepts `{ doseId?, medicationId, scheduledAt, actionAt }` with `X-Idempotency-Key` so offline confirmations always resolve even before pulling server `doseId`!)
  - `POST /api/v1/doses/snooze` (`{ doseId?, medicationId, scheduledAt, actionAt }` — rejects with `422 MAX_SNOOZE_REACHED` if `snooze_count >= 2`)
  - `GET /api/v1/seniors/{seniorId}/doses?from=YYYY-MM-DD&to=YYYY-MM-DD&status=...` (`RF-2.5` weekly/status chronological journal)
- **Missed Dose Detection (`RF-2.4`, `RG-3`):**
  - ShedLock job checks `dose_events` where `status IN ('PLANIFIEE', 'NOTIFIEE', 'REPORTEE')` and `effectiveDueTime + grace_minutes <= now()`.
  - Atomically transitions to `MANQUEE` and sets `missed_alert_triggered = true` **once and only once (`RG-3`)**.
  - If `medication.notify_caregivers_on_missed == true`, `schedule` (`BE-03`) emits `DoseMissedEvent`; **`platform` (`BE-06`) is the single sole owner** of creating the `MISSED_DOSE` notification/record and dispatching a **`RG-5`-compliant masked push** (`"Une prise programmée n'a pas été confirmée"`) **strictly to active caregivers with `receives_missed_dose_alerts = true`** (which structurally requires `can_view_medications = true`).

### 2.3 Medical Appointments (`RF-2.2`)
- **Endpoints:**
  - `GET / POST /api/v1/seniors/{seniorId}/appointments` (`can_view_appointments` / `can_edit_reminders`)
  - `PUT / DELETE /api/v1/appointments/{appointmentId}`
- **Fields:** `scheduledAt`, `location`, `motif`, `remindOffsetsMinutes` (default `[1440, 120]` = 24h before and 2h before), `status` (`PLANIFIE` | `HONORE` | `ANNULE`), `expectedVersion`, `clientUpdatedAt`.

### 2.4 Versioned Conflict Resolution (`RF-2.6` — Priority S) & Delta Sync
- `GET /api/v1/seniors/{seniorId}/sync?since=ISO-8601` returns changed `medications`, `dose_events`, `appointments`, `todayCheckin`, `wellbeingSettings`, and `conflicts` since timestamp.
- `GET /api/v1/medications/{id}/revisions` & `GET /api/v1/appointments/{id}/revisions` return historical `entity_revisions` snapshots when simultaneous Senior + Caregiver edits collided (`RF-2.6`).

### 2.5 Adherence & Check-in Statistics (`RF-5.6` — Priority C)
- `GET /api/v1/seniors/{seniorId}/stats?days=7|30`:
  - Returns **only** the sections permitted by the caller's `CareLink` (`RF-5.4`):
    - `medicationAdherence` (requires `can_view_medications`): `takenCount`, `missedCount`, `adherenceRatePercent`, daily breakdown array, and localized weekly summary text.
    - `checkinRegularity` (requires `can_view_checkins`): `confirmedDays`, `totalActiveDays`, `regularityRatePercent`, mood distribution, and daily breakdown array.
