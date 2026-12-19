# Spec 04 — Domain Spec: Daily Wellbeing, Escalation, Assistance, Voice & Operations

Covers **Module 3 (`RF-3.1..3.5`)**, **Module 4 (`RF-4.1..4.5`)**, **Module 5 (`RF-5.1..5.5`)**, and **Module 6 (`RF-6.1..6.3` + `dev,demo` Simulation)** under `/api/v1`.

---

## 1. Module 3 — Daily Check-in, Pause Mode & Escalation Engine

### 1.1 Single One-Tap Daily Check-in & Non-Blocking Mood (`RF-3.1`, `RF-3.2`, `RF-3.5`)
- **Primary Action (`POST /api/v1/seniors/{seniorId}/checkins` — *Snug / OneTap Safe* 1-Tap Pattern + 10s Non-Blocking Undo):**
  - Triggered immediately in **1 single tap** on the Senior's oversized `"Je vais bien"` button (or offline voice command `"Je vais bien"`). Zero confirmation modals ever block check-in!
  - **Accidental Tap Protection:** Immediately after confirming, the card displays a calm non-blocking **`"Annuler (10s)"` / `"تراجع"`** pill button (`≥ 56dp` height) for 10 seconds. Tapping Undo calls `DELETE /api/v1/seniors/{seniorId}/checkins/today` (permitted within 60 seconds of `confirmed_at` or cancels the pending local outbox mutation), restoring the unconfirmed state so an accidental bump never hides a real emergency.
  - In Phase 3 (`RF-3.5`), alongside the non-blocking 10s undo pill, a gentle 3-icon mood strip (`😊 Bien`, `😐 Moyen`, `😔 Fatigué`) slides in smoothly and auto-dismisses if untouched; tapping an icon patches `mood` via the same idempotent endpoint.
  - Payload: `{ localDate?: "YYYY-MM-DD", confirmedAtUtc, mood?: "GOOD" | "NEUTRAL" | "TIRED", source: "BUTTON" | "VOICE" | "OFFLINE_SYNC" }`.
  - Idempotent per `(senior_id, local_date)`: if already confirmed today, updates optional `mood` (`RF-3.5`) and returns `200 OK`.
  - If an open `ABSENCE` `AlertCase` already existed for `local_date` (e.g., senior checked in late or synced from offline), automatically transitions the alert to `RESOLVED` (`resolution_note = "AUTO_RESOLVED_BY_SENIOR_CHECKIN"`) and notifies alerted caregivers!
- **History & Calendar (`GET /api/v1/seniors/{seniorId}/checkins?from=YYYY-MM-DD&to=YYYY-MM-DD`):**
  - Accessible to `SENIOR` or `PROCHE` with `can_view_checkins`.
- **Wellbeing Window & Pause Mode (`GET / PUT /api/v1/seniors/{seniorId}/wellbeing-settings`, `RF-3.1`, `RF-3.4`):**
  - Configurable `windowStartTime` (default `06:00`), `deadlineTime` (default `11:00`), `graceMinutes` (default `30`).
  - **Pause Mode (`RF-3.4` — Priority S):** `SENIOR` or `PROCHE` (with `can_edit_reminders`) can set `{ pauseStart, pauseEnd (mandatory end timestamp), pauseReason }` for travel or hospitalization, suspending absence escalation until `pauseEnd`.

### 1.2 Absence Escalation State Machine (`RF-3.3`, `RG-4`, `RG-7`)
Evaluated every **1 minute** by `WellbeingEscalationJob` (guarded by PostgreSQL **ShedLock**, using senior's `timezone` — default `Africa/Casablanca`):

1. **Pre-checks:** Skip senior if `status != 'ACTIVE'`, if `pause_start <= now < pause_end`, or if a `daily_checkins` row exists for today's `local_date` in the senior's timezone.
2. **At `deadlineTime` (Client Local Alarm):** `LocalAlarmEngine` triggers a gentle local notification on the senior's device prompting `"Je vais bien"`.
3. **Level 1 (`now >= deadlineUtc + graceMinutes`, default `+30 min`):**
   - Inserts `alert_cases(alert_type='ABSENCE', local_date=today, status='OPEN', current_escalation_level=1, last_escalated_at=now)` — protected by `uq_daily_absence_alert` (`RG-4`: max 1 chain per senior per day).
   - Dispatches high-priority push/SSE alert to active caregivers with `receives_absence_alerts = true` at the **lowest available `escalation_rank`** (Rank 1).
4. **Level 2 (`status == 'OPEN'` and `now >= last_escalated_at + 20 min`):**
   - Updates `current_escalation_level = 2, last_escalated_at = now`.
   - Alerts active caregivers at the **second available `escalation_rank`** (Rank 2).
5. **Level 3 (`status == 'OPEN'` and `now >= last_escalated_at + 20 min`):**
   - Updates `current_escalation_level = 3, last_escalated_at = now`.
   - Broadcasts alert to **all remaining** active caregivers with `receives_absence_alerts = true`.
6. **Caregiver Acknowledgment & Resolution:**
   - `POST /api/v1/alerts/{alertId}/acknowledge` (*"Je l'appelle"*): Transitions `OPEN → ACKNOWLEDGED`, records `acknowledged_by` & `acknowledged_at`, **immediately halts further escalation (`RG-4`)**, and broadcasts `"Pris en charge par [Nom]"` to sibling caregivers.
   - `POST /api/v1/alerts/{alertId}/resolve { resolutionNote? }`: Transitions `OPEN | ACKNOWLEDGED → RESOLVED`.

---

## 2. Module 4 — Visual Contacts, Assistance Requests, SOS & Offline Voice

### 2.1 Visual Contact Directory (`RF-4.1`)
- `GET /api/v1/seniors/{seniorId}/contacts`: Projects active linked caregivers (`name`, `relationshipLabel`, `phone`, `escalationRank`, `avatarInitials`) + senior's `emergencyContactPhone` for 1-tap `tel:` dialing **and** optional 1-tap `https://wa.me/<phone>` WhatsApp call/message shortcut tailored for Moroccan families. Cached in Drift for 100% offline calling.

### 2.2 Assistance Requests & Urgent SOS (`RF-4.2`, `RF-4.3`, `RF-4.4`, `Section 3.4`)
- **Standard Assistance Request (`POST /api/v1/assistance-requests`):**
  - Senior picks 1 of 4 oversized icon cards: `CALL_ME` (*Appelle-moi*), `VISIT_ME` (*Viens me voir*), `GROCERIES` (*Courses*), `OTHER` (*Autre*), plus target caregiver(s) (default: all `receives_help_requests = true`).
- **Urgent SOS (`POST /api/v1/sos`):**
  - Immediately broadcasts a critical high-priority repeated notification (`SOS_URGENT`) to **all** active caregivers with `receives_help_requests = true`.
  - Senior UI immediately displays a 1-tap direct phone call button to the Rank-1 caregiver **and** clearly displays the `Section 3.4` warning (*"Ce bouton prévient vos proches choisis et ne contacte pas les services d'urgence"*).
- **Lifecycle State Machine (`RF-4.4`):**
  - `ENVOYEE` → `VUE` (when first caregiver opens request) → `ACCEPTEE` (`"Je m'en occupe"` via `PUT /api/v1/assistance-requests/{id}/status { status: "ACCEPTEE" }`, showing acceptor's name to all caregivers & senior to prevent duplicate trips!) → `TERMINEE` | `ANNULEE`.

### 2.3 Offline Voice Assistance (`RF-4.5` — Priority C)
Implemented inside Flutter's `VoiceAndA11yEngine` with **zero cloud API keys**:
1. **TTS Readout (`flutter_tts`):** Every reminder banner, medication card, and home summary includes a `"🔊 Écouter"` button reading the localized schedule aloud in French (`fr-FR`) or Arabic/Darija (`ar-MA` / `ar-SA`).
2. **Deterministic Voice Commands (`speech_to_text`):** Tapping the microphone button matches normalized utterances across French, Standard Arabic, and Moroccan Darija to 4 safe local intents:
   - **`NEXT_MEDICATION`:** *"Quel est mon prochain médicament ?"* / *"ما هو دوائي القادم؟"* / *"شنو هو الدوا الجاي ديالي؟"* → Reads next scheduled dose time & medication aloud.
   - **`CONFIRM_CHECKIN`:** *"Je vais bien"* / *"أنا بخير"* / *"أنا بيخير الحمد لله"* → Triggers daily check-in with voice confirmation.
   - **`OPEN_HELP`:** *"J'ai besoin d'aide"* / *"أحتاج مساعدة"* / *"عاونوني"* → Opens the Assistance Request screen (never auto-fires SOS without visual confirmation to prevent accidental false alarms).
   - **`CALL_CONTACT`:** *"Appelle [Nom]"* / *"اتصل بـ [الاسم]"* / *"عيط لـ [الاسم]"* → Opens the 1-tap call confirmation card for the matched linked caregiver.

---

## 3. Module 5 — Caregiver Dashboard & Notification Center

### 3.1 Multi-Senior Permission-Filtered Overview (`RF-5.1`, `RF-5.2`, `RF-5.4`, `RF-5.5`)
- `GET /api/v1/caregiver/seniors`: Lists all seniors linked (`ACTIF` or `EN_ATTENTE`) to the logged-in caregiver (`RF-5.5` multi-senior switcher).
- `GET /api/v1/caregiver/seniors/{seniorId}/overview`:
  - Returns a unified dashboard DTO with `grantedPermissions` and **strict server-side omission (`RF-5.4`)**:
    - `todayCheckin`: Present **only** if `can_view_checkins == true` (otherwise `null`).
    - `todayDosesSummary` & `upcomingMedications`: Present **only** if `can_view_medications == true` (otherwise `null`).
    - `upcomingAppointments`: Present **only** if `can_view_appointments == true` (otherwise `null`).
    - `openAlerts`: Includes `ABSENCE` alerts if `receives_absence_alerts == true`, and includes `MISSED_DOSE` alerts **only if `receives_missed_dose_alerts == true`** (`RG-1`, `RF-5.4`).
    - `openAssistanceRequests`: Present if `receives_help_requests == true`.
    - `pauseStatus`: Active pause window if paused.

### 3.2 Real-Time Notification Center (`RF-5.3`)
- `GET /api/v1/notifications?unreadOnly=false&page=0&size=20`: Lists alerts, missed doses, help requests, SOS, schedule edits, and conflict notices with lifecycle status (`read`, `acknowledged`, `resolved`).
- `PUT /api/v1/notifications/{id}/read`: Marks notification read.
- `POST /api/v1/devices { fcmToken, platform }`: Registers FCM device token when real Firebase is enabled (`FIREBASE_ENABLED=true` opt-in profile delivered in **Phase 2 MVP `BE-06` & `FE-06`** and verified on a physical closed-app phone so background safety alerts never rely solely on open SSE connections!).
- `GET /api/v1/notifications/stream`: Authenticated **Server-Sent Events (SSE)** endpoint delivering instant zero-secret push events on any laptop (Web, Emulator, Desktop) when `FIREBASE_ENABLED=false`, paired in **Phase 2 MVP (`BE-06`)** with **Mailpit/SMTP Email + WhatsApp/SMS critical fallback** for `ABSENCE_ALERT` and `SOS_URGENT`.

---

## 4. Module 6 — Privacy-Blind Admin Console, Retries & `dev,demo` Simulation

### 4.1 Privacy-Blind Admin Console (`RF-6.1`, `RF-6.2`)
Accessible strictly to `role == 'ADMIN'` via `AdminConsoleShell` (Flutter Web & Mobile):
- `GET /api/v1/admin/system-health`: Database, ShedLock scheduler heartbeat, SSE/FCM transport mode, and aggregate notification delivery metrics (`SENT`, `DELIVERED`, `READ`, `FAILED` counts & failure rate) — **zero personal content**.
- `GET /api/v1/admin/users?role=&status=&q=`: Lists technical account metadata (`id`, `role`, `status`, `createdAt`, `lockedUntil`, masked identifier `y***@emsi.ma`).
- `PUT /api/v1/admin/users/{userId}/status { status: "ACTIVE" | "BLOCKED", reason }`: Blocks/unblocks abusive accounts, revokes active tokens immediately, and writes to `audit_logs`.
- `GET /api/v1/admin/audit-logs?action=&from=&to=`: Paginated security & consent audit trail (`RF-6.2`) without medication/clinical fields.

### 4.2 Notification Delivery Tracking, Retries & Morocco WhatsApp/SMS/Email Fallback (`RF-6.3`, `Section 14`)
- Failed push deliveries (`delivery_status = 'FAILED'`) schedule automatic retries with exponential backoff (`+30s`, `+2m`, `+10m`, max 3 retries) via ShedLock retry worker.
- **Multi-Channel Critical Fallback (*AllsOK* pattern tailored for Morocco):** For critical alerts (`ABSENCE_ALERT`, `SOS_URGENT`), when primary push fails or remains unacknowledged at Level 2 escalation:
  1. Sends localized **Email Alert** to the caregiver's verified email (captured automatically in **Mailpit** `http://localhost:8025` during local dev/demo).
  2. Dispatches **`RG-5`-safe WhatsApp / SMS Fallback** via `WhatsAppSmsFallbackAdapter` (zero-secret default `MESSAGING_FALLBACK_PROVIDER=mock` persists to `outbound_fallback_messages` exposed at `GET /api/v1/dev/outbound-messages`; pluggable to `meta_whatsapp` or `twilio_sms` via `.env`).

### 4.3 `dev,demo` Simulation Controller & Synthetic Moroccan Seed Data (`RG-8`)
Active **exclusively** when Spring profile `demo` or `dev` is enabled (disabled and excluded in `prod`):
- **Pre-Seeded Moroccan Synthetic Family (`POST /api/v1/dev/seed/reset`, also run automatically on empty dev DB):**
  - **Senior 1:** *Hajj Ahmed Bennani* (`+212600000001`, PIN `1234`, locale `ar_MA`, timezone `Africa/Casablanca`, 3 realistic fictional medications + 1 cardiology checkup appointment).
  - **Senior 2:** *Lalla Fatima Alaoui* (`+212600000002`, PIN `5678`, locale `fr`, demonstrates multi-senior `RF-5.5`).
  - **Caregiver 1 (Rank 1 — Full Permissions):** *Youssef Bennani* (`youssef.demo@amansenior.ma`, password `DemoPass123!`, Fils).
  - **Caregiver 2 (Rank 2 — Partial Permissions, Medications Masked!):** *Khadija Bennani* (`khadija.demo@amansenior.ma`, password `DemoPass123!`, Fille — `can_view_checkins=true`, `can_view_medications=false`, ideal for proving `RF-5.4` server-side masking live before the jury!).
  - **Admin:** *Admin Technique* (`admin.demo@amansenior.ma`, password `AdminPass123!`).
- **Time-Travel Endpoints for Instant Jury Demo:**
  - `POST /api/v1/dev/clock/advance { minutes: 35 }` — Advances `TimeProvider` and immediately runs `WellbeingEscalationJob` + `MissedDoseJob`, allowing the 30m grace → Rank 1 → +20m Rank 2 escalation chain to be demonstrated live in under 60 seconds!
  - `POST /api/v1/dev/clock/reset` — Resets `TimeProvider` back to real UTC wall clock.
