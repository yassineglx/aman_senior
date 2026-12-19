# Aman Senior — Full PFA Vertical-Slice Implementation Plan (v2.0)

> **For agentic workers:** REQUIRED SUB-SKILL: Run `node scripts/state.mjs` and read `AGENTS.md` FIRST, then use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement **one `READY` vertical-slice ticket per session**. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and release the complete **Aman Senior** platform (100% of EMSI 5IIR Cahier des Charges `M + S + C` requirements, supervisor-validated UML/OpenAPI dossier, zero-secret cross-OS Docker/Mock/SSE stack + real-phone FCM & Morocco WhatsApp/SMS/Email safety alerts, unified Flutter Android/iOS/Web app, Spring Boot 3.4 Modular Monolith, and Google Play 14-day closed release) across **4 unified Phases (27 conflict-free vertical tickets)**.

**Architecture:**
- **OpenAPI Contract-First Decoupling (`DOCS-00`):** `DOCS-00` publishes `docs/api/openapi.yaml` and a zero-dependency OpenAPI Mock Server (`:8081`) in **Phase 1**, allowing `FE-01..FE-06` to execute **in parallel** with `BE-01..BE-06` (cutting the critical path from 8 sequential steps down to 5).
- **Collision-Free Parallelism:** Ticket state lives in one isolated JSON file per ticket (`state/tickets/<ID>.json`) with `READY` computed dynamically by `node scripts/state.mjs` (never hand-edited). Backend modules use disjoint Flyway version ranges (`V100__..V600__` with `out-of-order=true`); Flutter `SeniorShell` uses 4 isolated Riverpod slot providers so parallel `FE-03/04/05` tickets never touch the same file.
- **Deep Modules:** 5 Spring Modulith backend modules (`identity`, `schedule`, `wellbeing`, `assistance`, `platform`) enforced by ArchUnit + 4 Flutter core engines (`SessionAndApiEngine`, `SyncAndStorageEngine`, `LocalAlarmEngine`, `VoiceAndA11yEngine`).

**Tech Stack:** Java 21, Spring Boot 3.4, Spring Modulith, Spring Security (JWT + Argon2id + AES-256-GCM with prod fail-fast key validator), PostgreSQL 16 + Flyway, ShedLock, Mailpit, FCM + SSE + WhatsApp/SMS/Email fallback, Docker Compose, Nginx TLS, k6, Testcontainers; Flutter 3.x (Dart 3), Riverpod, Drift (SQLite + Web WASM), Dio, `flutter_local_notifications`, `timezone` (`Africa/Casablanca`), `flutter_tts`, `speech_to_text`, `intl` (`fr`, `ar`, `ar_MA`); Node.js (`scripts/state.mjs` & `scripts/mock-api-server.mjs`).

**Spec:** [2026-12-19-aman-senior-design.md](../specs/2026-12-19-aman-senior-design.md) and indexed domain specs `docs/specs/01..06-*.md`.

---

## Global Constraints

- **Atomic Ticket Claiming & 48h Stale Rule:** Claim via `git checkout main && git pull --rebase origin main && node scripts/state.mjs claim <ID> <owner>`, then **immediately commit and `git push origin main`** before branching. A rejected push means your teammate claimed first — reset to `origin/main` and pick another `READY` ticket. Any `IN_PROGRESS` ticket untouched for `> 48 hours` may be reclaimed with `--reclaim-stale`.
- **Zero-Conflict State & Escalation Inbox:** Never hand-edit `state.md` to flip downstream rows; `node scripts/state.mjs` computes `READY`/`BLOCKED` dynamically from `state/tickets/<ID>.json`. Report any cross-stack OpenAPI mismatch in `state/blockers.md` (`node scripts/state.mjs block <ID> "<reason>"`) — never hack across `backend/` and `app/` in one ticket.
- **Green CI on `main` Gate:** No ticket may be marked `DONE` until its PR/merge passes GitHub Actions CI (`ci.yml`) on `main`.
- **Shift-Left RBAC Security:** Every `BE-01..BE-08` ticket MUST include its own `*AccessDeniedTest` covering `401`, `403 ADMIN blindness`, `403 IDOR`, `403 missing permission flag`, and `403 revoked link` for every endpoint it introduces.
- **7 Explicit Permissions & Single Alert Owner:** `care_links` exposes 7 boolean flags (`can_view_checkins`, `can_view_medications`, `can_view_appointments`, `can_edit_reminders`, `receives_absence_alerts`, `receives_missed_dose_alerts` [requires `can_view_medications`], `receives_help_requests`) + `escalation_rank (1..5)`. `platform` (`BE-06`) is the **sole owner** of `MISSED_DOSE` alert dispatch (`wellbeing` / `BE-04` owns strictly daily check-in `ABSENCE` escalation).
- **Production Crypto Fail-Fast & Ramadan Timezone Safety:** Outside `dev`/`demo`/`test`, `EncryptionKeyValidator` aborts startup if `APP_FIELD_ENCRYPTION_KEY` is missing or equals the dev key. All schedule & deadline computations resolve `(LocalDate, LocalTime)` per calendar day through IANA `Africa/Casablanca` rules (tested across **Feb–Mar 2027 Ramadan `UTC+1 ↔ UTC+0`** transitions).
- **Pre-Agreed Week-9 Triage / Slip Order:** Phase 2 (`BE-01..06`, `FE-01..06`) targets the Week 9 Priority-M freeze. If schedule pressure hits in Week 8, defer to Phase 3 in this strict order: *(1) camera QR senior onboarding UI (keep 8-char code pairing in MVP), (2) caregiver remote schedule CRUD editor UI (keep senior CRUD + caregiver masked read dashboard + alerts in MVP), (3) secondary appointment list filter polish*.

## Review Focus

1. **Morocco Ramadan `UTC+1 ↔ UTC+0` clock shift (Feb–Mar 2027) across rolling 7-day schedules & 11:00 absence checks:** Pre-computing 7 days of `08:00` doses across Ramadan entry (`UTC+1 → UTC+0`) and exit (`UTC+0 → UTC+1`) produces `07:00Z` before Ramadan and `08:00Z` during Ramadan (keeping wall-clock `08:00` exact, zero 1-hour drift) (`BE-00`, `BE-03`, `FE-03`).
2. **Accidental 1-tap check-in masking a real emergency vs late offline check-in after escalation:** 1 tap confirms `"Je vais bien"` with zero modals AND exposes a 10-second non-blocking `"Annuler (10s)"` undo (`DELETE /seniors/{id}/checkins/today` within 60s); conversely, a genuine offline check-in syncing after Level-1 escalation auto-resolves the `ABSENCE` alert (`BE-04`, `FE-04`).
3. **Production startup with default dev `APP_FIELD_ENCRYPTION_KEY` or mid-escalation link revocation (`RG-6`):** Booting with `SPRING_PROFILES_ACTIVE=prod` and the dev key fails fast on startup (`BE-00`); revoking Rank-2's `CareLink` at Level 1 skips Rank-2 cleanly at the `+20m` escalation tick (`BE-04`).
4. **Future-skewed phone clock (`+2h`) on offline edit & Arabic-Indic digits (`٠..٩`) on PIN/code inputs:** Server LWW clamps `clientUpdatedAt` to `min(clientUpdatedAt, serverNow + 5m)` (`BE-07`); PIN/phone/invite inputs normalize `٠..٩` → `0..9` (`BE-00`, `BE-01`, `FE-01`).
5. **High-frequency regimens (`> 64` weekly alarms) on iOS & closed-app safety alerts on Android OEMs:** `LocalAlarmEngine` caps OS pending notifications at `60 + 4 = 64` (`FE-03`) and physical-phone evidence logs verify Xiaomi/Samsung/Huawei offline alarms (`docs/evidence/FE-03-oem-alarms.md`) and swiped-closed real FCM SOS/Absence delivery (`docs/evidence/FE-06-real-phone-fcm.md`).

---

## Phase 1 — Supervisor Design Dossier, OpenAPI Mock, Clean Scaffolding & `UI-00a` (Weeks 1–2)

### Ticket `DOCS-00`: Supervisor Validation Dossier (UML, MCD/MLD, `openapi.yaml` & `:8081` Mock Server)

- **Blocked By:** None
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`
- **Files:**
  - Create: `docs/uml/{use-cases.md, class-diagram.md, sequence-diagrams.md, state-machines.md, mcd-mld.md}`, `docs/specs/traceability-matrix.md`
  - Create: `docs/api/openapi.yaml` (complete `/api/v1` OpenAPI 3.1 contract), `scripts/mock-api-server.mjs`, `scripts/mock-api-server.test.mjs`
- **Interfaces:**
  - Produces: Supervisor-ready UML & MCD/MLD package (`Section 8.1` & `13 Étape 3–4`), authoritative `docs/api/openapi.yaml`, and zero-dependency `node scripts/mock-api-server.mjs` serving deterministic synthetic Moroccan responses (`Hajj Ahmed`, `Youssef`, `Khadija`, `Admin`) on `http://localhost:8081/api/v1/*` so `FE-01..FE-06` never block on `BE-01..BE-06`.
- **Acceptance Criteria:**
  - `node --test scripts/mock-api-server.test.mjs` passes (`200`/`201`/`403` contract responses for auth, links, medications, doses, checkins, undo, alerts, assistance, SOS, overview masking for Khadija, and admin).
  - All 5 UML/MCD-MLD documents cover the 7-boolean `CareLink` matrix and all 3 core state machines (`DoseEvent`, `AlertCase`, `AssistanceRequest`).
- [ ] **Step 1: Write `scripts/mock-api-server.test.mjs`** asserting OpenAPI file validity and mock endpoints (`/auth/login`, Khadija masked `/caregiver/seniors/{id}/overview`, `/seniors/{id}/checkins` + `DELETE .../today`).
- [ ] **Step 2: Run `node --test scripts/mock-api-server.test.mjs`** → Expected: FAIL.
- [ ] **Step 3: Author `docs/uml/*.md`, `docs/specs/traceability-matrix.md`, `docs/api/openapi.yaml`, and `scripts/mock-api-server.mjs`**.
- [ ] **Step 4: Run `node --test scripts/mock-api-server.test.mjs`** → Expected: PASS.
- [ ] **Step 5: Complete `DOCS-00` via `node scripts/state.mjs` and commit** (`docs(architecture): add supervisor UML/MCD dossier, OpenAPI 3.1 contract, and mock API server`).

---

### Ticket `INFRA-00`: Conflict-Free State CLI, Zero-Secret Docker Stack & CI Gate

- **Blocked By:** None
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Files:**
  - Create: `scripts/state.mjs`, `scripts/state.test.mjs`, `state/tickets/*.json` (27 ticket manifests), `state/log.md`, `state/blockers.md`
  - Create: `docker-compose.yml` (PostgreSQL 16 + Mailpit + `mock-api` `:8081` + `backend` `:8080`), `.env.example`, `.gitignore`, `.github/workflows/ci.yml`, `infra/nginx/nginx.conf`, `scripts/verify-infra.ps1`, `scripts/verify-infra.sh`
- **Interfaces:**
  - Produces: `node scripts/state.mjs [status|ready|claim|complete|review|block|render]`, zero-secret Docker stack, and GitHub Actions `ci.yml` gating `main` merges across `state-check`, `backend-ci`, and `flutter-ci`.
- **Acceptance Criteria:**
  - `node --test scripts/state.test.mjs` verifies dynamic `READY`/`BLOCKED` resolution, 48h stale-claim detection & `--reclaim-stale`, 24h `WAITING_HUMAN_REVIEW` `PROVISIONAL_UI` flag, and zero cross-ticket JSON mutation on `complete`.
  - `docker-compose.yml` defines healthchecked `postgres`, `mailpit`, `mock-api`, and `backend` with safe `${VAR:-default}` fallbacks.
- [ ] **Step 1: Write `scripts/state.test.mjs`** testing DAG `READY` calculation, 48h stale reclamation, and `UI-00a` 24h SLA detection.
- [ ] **Step 2: Run `node --test scripts/state.test.mjs`** → Expected: FAIL.
- [ ] **Step 3: Implement `scripts/state.mjs`, 27 `state/tickets/*.json` files, `docker-compose.yml`, `.env.example`, `.gitignore`, `infra/nginx/nginx.conf`, `verify-infra.*`, and `.github/workflows/ci.yml`**.
- [ ] **Step 4: Run `node --test scripts/state.test.mjs` and `node scripts/state.mjs status`** → Expected: PASS.
- [ ] **Step 5: Complete `INFRA-00` and commit** (`chore(infra): add conflict-free state CLI, zero-secret docker stack, and CI workflow`).

---

### Ticket `BE-00`: Spring Boot 3.4 Modular Monolith, ArchUnit, Prod Crypto Guard & Ramadan Clock

- **Blocked By:** `INFRA-00`
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/02-data-model-security-and-sync.md`
- **Files:**
  - Create: `backend/pom.xml`, `backend/mvnw`, `backend/mvnw.cmd`, `backend/.mvn/wrapper/maven-wrapper.properties`, `backend/Dockerfile` (`apk add --no-cache tzdata`)
  - Create: `backend/src/main/resources/{application.yml, application-dev.yml, application-demo.yml, application-prod.yml, application-test.yml}`, `db/migration/V100__baseline_and_shedlock.sql`
  - Create: `backend/src/main/java/ma/emsi/amansenior/AmanSeniorApplication.java`, `shared/{TimeProvider.java, MutableTimeProvider.java, LocalScheduleClock.java, EncryptionKeyValidator.java, SensitiveStringConverter.java, DigitNormalizer.java, AuthenticatedPrincipal.java, CarePermission.java, Role.java, DomainException.java, ApiProblemExceptionHandler.java}`
  - Create: 5 module root packages + `package-info.java` + Facade interfaces (`identity`, `schedule`, `wellbeing`, `assistance`, `platform`)
  - Test: `backend/src/test/java/ma/emsi/amansenior/{ModulithArchitectureTest.java, shared/SensitiveStringConverterTest.java, shared/EncryptionKeyValidatorTest.java, shared/RamadanClockTransitionTest.java, shared/DigitNormalizerTest.java}`
- **Interfaces:**
  - Produces: `TimeProvider`, `LocalScheduleClock.resolveDailySlot(LocalDate, LocalTime, ZoneId)` (Ramadan-safe), `SensitiveStringConverter` + `EncryptionKeyValidator` (prod fail-fast), `DigitNormalizer.toAsciiDigits`, 7-value `CarePermission` enum (incl. `RECEIVES_MISSED_DOSE_ALERTS`), disjoint Flyway config (`out-of-order: true`, `V100__`), and zero-Docker H2 PostgreSQL-mode `test` profile + Testcontainers `postgres-it` profile.
- **Acceptance Criteria:**
  - `cd backend && mvn test` passes 100% locally (even without Docker) and in CI:
    1. `ModulithArchitectureTest` verifies 5 deep module boundaries.
    2. `EncryptionKeyValidatorTest` proves startup throws `IllegalStateException` under `prod` profile if key is blank or matches dev default (*Review Focus #3*).
    3. `RamadanClockTransitionTest` proves `08:00` and `11:00` in `Africa/Casablanca` stay exact across Morocco's `UTC+1 ↔ UTC+0` shifts (*Review Focus #1*).
    4. `DigitNormalizerTest` normalizes `٠١٢٣٤٥٦٧٨٩` → `0123456789` (*Review Focus #4*).
- [ ] **Step 1: Create `backend/pom.xml` and write failing `ModulithArchitectureTest`, `SensitiveStringConverterTest`, `EncryptionKeyValidatorTest`, `RamadanClockTransitionTest`, and `DigitNormalizerTest`**.
- [ ] **Step 2: Run `mvn test` in `backend/`** → Expected: FAIL.
- [ ] **Step 3: Implement `shared` classes, 5 Spring Modulith module roots, `V100__baseline_and_shedlock.sql`, `application*.yml`, `Dockerfile`, and Maven Wrapper**.
- [ ] **Step 4: Run `mvn test` in `backend/`** → Expected: PASS (`0` failures).
- [ ] **Step 5: Complete `BE-00` and commit** (`feat(backend): scaffold Spring Modulith, prod crypto fail-fast, and Morocco Ramadan clock`).

---

### Ticket `FE-00`: Unified Flutter App, 4 Deep Core Engines & Collision-Free Slot Shells

- **Blocked By:** None
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/05-ui-design-system-and-a11y.md`
- **Files:**
  - Create: `app/pubspec.yaml`, `app/analysis_options.yaml`, `app/l10n.yaml`, `app/lib/l10n/{app_fr.arb, app_ar.arb, app_ar_MA.arb}`, `app/lib/main.dart`
  - Create: `app/lib/core/session/session_and_api_engine.dart` (supports `:8080` real API & `:8081` OpenAPI mock server), `app/lib/core/storage_sync/{sync_and_storage_engine.dart, outbox_store.dart}`, `app/lib/core/alarms/{local_alarm_engine.dart, casablanca_schedule_calculator.dart}`, `app/lib/core/voice_a11y/{voice_and_a11y_engine.dart, digit_normalizer.dart}`
  - Create: `app/lib/design_system/aman_theme.dart` (`Light`, `Dark`, `HighContrast` WCAG tokens), `app/lib/shells/{senior_home_slots.dart, senior_shell.dart, caregiver_shell.dart, admin_shell.dart}`
  - Test: `app/test/core/{theme_contrast_test.dart, digit_normalizer_test.dart, outbox_fifo_test.dart, rolling_64_cap_calculator_test.dart}`
- **Interfaces:**
  - Produces: 4 deep engine contracts + `AmanTheme` + **`senior_home_slots.dart`** (`nextMedicationSlotProvider`, `dailyCheckinSlotProvider`, `quickContactsSlotProvider`, `assistanceAndVoiceBarSlotProvider`) so `FE-03`, `FE-04`, and `FE-05` plug into Senior Home via Riverpod overrides with **zero shared file edits**.
- **Acceptance Criteria:**
  - `flutter analyze && flutter test && flutter build web` pass in GitHub Actions `flutter-ci` (and locally wherever Flutter SDK is installed).
  - Unit tests verify WCAG `≥ 4.5:1` / `≥ 7.0:1` theme contrast ratios, Arabic digit normalization, FIFO outbox ordering, and `≤ 64` rolling notification cap.
- [ ] **Step 1: Write `theme_contrast_test.dart`, `digit_normalizer_test.dart`, `outbox_fifo_test.dart`, and `rolling_64_cap_calculator_test.dart`**.
- [ ] **Step 2: Implement `pubspec.yaml`, strict lints, `fr`/`ar`/`ar_MA` ARBs, `AmanTheme`, 4 core engines, and slot-based `SeniorShell` / `CaregiverShell` / `AdminConsoleShell`**.
- [ ] **Step 3: Verify via `flutter analyze && flutter test` (locally or via `flutter-ci` on `main`)** → Expected: PASS.
- [ ] **Step 4: Complete `FE-00` once `flutter-ci` passes on `main`**.

---

### Ticket `UI-00a`: Batch A Reference PNGs (`01`, `02`, `05`) — Unblocks `FE-01` & `FE-02` (`24h SLA`)

- **Blocked By:** None
- **Required Spec Reading:** `docs/specs/05-ui-design-system-and-a11y.md`
- **Reference Inspiration:** `docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png`, `docs/design/inspiration/02-soft-rounded-header-card-style.png`
- **Files:**
  - Create: `docs/design/references/{01-onboarding-consent-disclaimer-fr.png, 02-senior-pin-qr-login-ar.png, 05-senior-pairing-permissions-fr.png, README.md}`
- **Acceptance Criteria:**
  - All 3 Batch-A PNGs embody the gentle airy rounded aesthetic of `docs/design/inspiration/`, *"Rassurer vos proches, sans surveillance"* framing, RTL Arabic PIN pad (`02`), and 7-toggle permission matrix (`05`, including `receives_missed_dose_alerts`).
  - Ticket enters `WAITING_HUMAN_REVIEW` (`node scripts/state.mjs review UI-00a`). Unblocks `FE-01`/`FE-02` immediately upon human sign-off (or in `PROVISIONAL_UI` mode if unreviewed after 24h).
- [ ] **Step 1: Generate `01`, `02`, and `05` high-resolution PNGs + `docs/design/references/README.md`**.
- [ ] **Step 2: Verify PNG dimensions and non-empty payloads**.
- [ ] **Step 3: Mark `UI-00a` → `WAITING_HUMAN_REVIEW` and request human visual approval**.

---

## Phase 2 — Priority `M` MVP Core Vertical Slices (Weeks 3–9 — Hard Week 9 Gate)

### Ticket `UI-00b`: Batch B Senior Core Reference PNGs (`03, 04, 06, 07, 08, 09, 10, 11`) (`24h SLA`)
- **Blocked By:** `UI-00a` (style continuity)
- **Required Spec Reading:** `docs/specs/05-ui-design-system-and-a11y.md`
- **Files:** Create `docs/design/references/{03..04, 06..11}-*.png` (showing 1-tap `"Je vais bien"` + 10s `"Annuler"` undo on `08`, pill-form icons with `✓` on `03/04/06/07`, 1-tap contacts & SOS disclaimer on `09/10`, RTL voice sheet on `11`).
- **Acceptance Criteria:** Enters `WAITING_HUMAN_REVIEW`; unblocks `FE-03`, `FE-04`, `FE-05`, `FE-07` on human sign-off (or 24h provisional rule).

### Ticket `UI-00c`: Batch C Caregiver & Admin Reference PNGs (`12, 13, 14, 15, 16`) (`24h SLA`)
- **Blocked By:** `UI-00a`
- **Required Spec Reading:** `docs/specs/05-ui-design-system-and-a11y.md`
- **Files:** Create `docs/design/references/{12..16}-*.png` (showing masked `"Non partagé"` dignity card on `12`, schedule editor on `13`, `"Je l'appelle"` / `"Je m'en occupe"` alerts on `14`, `98%` adherence ring on `15`, Web Admin Console on `16`).
- **Acceptance Criteria:** Enters `WAITING_HUMAN_REVIEW`; unblocks `FE-06` and `FE-08` on human sign-off (or 24h provisional rule).

---

### Ticket `BE-01`: Identity, Auth, Lockout, Disclaimer & CNDP Slice + `IdentityAccessDeniedTest` (`RF-1.1, 1.2, 1.6, §3.4`)
- **Blocked By:** `BE-00`, `DOCS-00`
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/api/openapi.yaml`
- **Files:** Create `V201__identity_users_and_tokens.sql`, `identity/{IdentityFacade.java, ...}`, `identity/internal/{AuthController.java, UserProfileController.java, ...}`, `test/.../identity/{AuthAndCndpIntegrationTest.java, IdentityAccessDeniedTest.java}`.
- **Acceptance Criteria:** Matches `docs/api/openapi.yaml`; Argon2id PIN/password + Arabic digit `١٢٣٤` normalization; 5-attempt `423` lockout; refresh-token family replay revocation; CNDP export/anonymization; `IdentityAccessDeniedTest` passes (`401`/`403`) + green CI on `main`.

### Ticket `BE-02`: Bidirectional Pairing, 7-Toggle + Rank Permissions & Audit Slice + `PairingAccessDeniedTest` (`RF-1.3, 1.4, 6.2, RG-1, RG-2, RG-6`)
- **Blocked By:** `BE-01`
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/api/openapi.yaml`
- **Files:** Create `V202__invitations_carelinks.sql` (`7` booleans incl. `receives_missed_dose_alerts` + `chk_missed_dose_requires_med_view`), `V601__audit_logs.sql`, `@careAuth` evaluator, `PairingAccessDeniedTest.java`.
- **Acceptance Criteria:** Bidirectional 8-char/QR 24h single-use invites + `/auth/onboard-via-qr`; max 5 `ACTIF` links; all 7 booleans default `FALSE`; disabling `canViewMedications` forces `receivesMissedDoseAlerts = false`; instant revocation (`403`) + `audit_logs` row; `PairingAccessDeniedTest` passes + green CI on `main`.

### Ticket `BE-03`: Encrypted Medications, Ramadan-Safe `DoseEvent` State Machine & Appointments Slice + `ScheduleAccessDeniedTest` (`RF-2.1..2.5, RG-3`)
- **Blocked By:** `BE-02`
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/api/openapi.yaml`
- **Files:** Create `V301__medications_doses_and_appointments.sql` (disjoint `V300` range — zero collision with `BE-04`/`BE-05`!), `schedule/` facade & internal services using `LocalScheduleClock`, `ScheduleAndRamadanDoseTest.java`, `ScheduleAccessDeniedTest.java`.
- **Acceptance Criteria:** AES-GCM ciphertext verified in DB; 7-day materializer passes Feb/Mar 2027 Ramadan `UTC+1 ↔ UTC+0` 0-drift test; max 2 snoozes (`422` on 3rd); single `MANQUEE` transition emitting `DoseMissedEvent` (alert dispatch left strictly to `BE-06`!); `ScheduleAccessDeniedTest` (`403` for `ADMIN`, unlinked `PROCHE`, or missing `CAN_VIEW_MEDICATIONS`/`CAN_EDIT_REMINDERS`) passes + green CI on `main`.

### Ticket `BE-04`: 1-Tap Check-in (with 60s Undo Window) & Ramadan-Safe Absence Escalation Slice + `WellbeingAccessDeniedTest` (`RF-3.1..3.3, RG-4, RG-7`)
- **Blocked By:** `BE-02` *(parallel with `BE-03` & `BE-05`!)*
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/api/openapi.yaml`
- **Files:** Create `V401__wellbeing_checkins_and_alerts.sql` (disjoint `V400` range!), `wellbeing/` facade & `WellbeingEscalationJob` (owns strictly `ABSENCE` alerts), `DELETE /api/v1/seniors/{id}/checkins/today` (60s undo guard), `WellbeingEscalationIntegrationTest.java`, `WellbeingAccessDeniedTest.java`.
- **Acceptance Criteria:** `DELETE .../checkins/today` succeeds within 60s of confirmation and rejects (`409 UNDO_WINDOW_EXPIRED`) afterward; late offline check-in auto-resolves open `ABSENCE` alert; mid-escalation revoked Rank-2 is skipped; Ramadan `11:00 Africa/Casablanca` deadline stays exact; `WellbeingAccessDeniedTest` passes + green CI on `main`.

### Ticket `BE-05`: Visual Contacts (`tel:`/`wa.me`), Help Request Lifecycle & Urgent SOS Slice + `AssistanceAccessDeniedTest` (`RF-4.1..4.4`)
- **Blocked By:** `BE-02` *(parallel with `BE-03` & `BE-04`!)*
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/api/openapi.yaml`
- **Files:** Create `V501__assistance_requests.sql` (disjoint `V500` range!), `assistance/` facade & internal endpoints, `AssistanceAndSosIntegrationTest.java`, `AssistanceAccessDeniedTest.java`.
- **Acceptance Criteria:** `ENVOYEE → VUE → ACCEPTEE ("Je m'en occupe") → TERMINEE | ANNULEE` lifecycle + SOS broadcast event; `AssistanceAccessDeniedTest` passes + green CI on `main`.

### Ticket `BE-06`: Real FCM + SSE + Morocco Email/WhatsApp/SMS Safety Alerts, Sole `MISSED_DOSE` Dispatcher, Masked Caregiver Overview & `dev,demo` Seed/Clock Slice (`RF-5.1..5.4, RG-1, RG-5, RG-8, §14`)
- **Blocked By:** `BE-03`, `BE-04`, `BE-05`
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`, `docs/api/openapi.yaml`
- **Files:** Create `V602__notifications_devices_and_fallbacks.sql`, `platform/internal/{FcmPushAdapter.java, SseAndMailpitPushAdapter.java, WhatsAppSmsFallbackPort.java, MockWhatsAppSmsAdapter.java, CloudWhatsAppSmsAdapter.java, DomainAlertNotificationListener.java, CaregiverDashboardController.java, DemoSimulationController.java, MoroccanSyntheticDataSeeder.java}`, `CaregiverMaskingAndSafetyAlertTest.java`, `PlatformAccessDeniedTest.java`.
- **Acceptance Criteria:**
  - **Sole `MISSED_DOSE` Alert Owner:** Dispatches `MISSED_DOSE` alerts **only** to active caregivers with `receives_missed_dose_alerts = true` (`RG-1` zero leak to Khadija).
  - **Closed-App Safety Delivery in MVP:** Supports opt-in `FIREBASE_ENABLED=true` real Firebase Admin FCM push + critical Email (Mailpit/SMTP) & WhatsApp/SMS fallback (`ABSENCE_ALERT`, `SOS_URGENT`) right in Phase 2 MVP, with zero medication names in any push/SMS/WhatsApp payload (`RG-5`).
  - `PlatformAccessDeniedTest` passes + green CI on `main`.

---

### Ticket `FE-01`: Onboarding, Consent/Disclaimer, Senior PIN Auth & CNDP Settings UI Slice (`RF-1.1, 1.2, 1.6, §3.4`)
- **Blocked By:** `FE-00`, `DOCS-00` (**runs against `:8081` OpenAPI mock without waiting for `BE-01`!**), `UI-00a`
- **Required Spec Reading:** `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/05-ui-design-system-and-a11y.md`, `docs/api/openapi.yaml`
- **Reference Images:** `docs/design/inspiration/01..02-*.png`, `docs/design/references/01-*.png`, `02-*.png`
- **Files:** Create shared `app/lib/design_system/{senior_scaffold.dart, senior_action_card_button.dart, binary_confirm_dialog.dart, non_medical_disclaimer_card.dart}`, `features/onboarding_auth/*`, `onboarding_and_pin_a11y_test.dart`.
- **Acceptance Criteria:** Works against `:8081` mock and `:8080` real API; `≥ 64dp` PIN keys normalizing `٠..٩` → `0..9`; *"Rassurer vos proches, sans surveillance"* copy; mandatory `Section 3.4` disclaimer gate; `0` overflow at `200%` text scale in `fr` (LTR) & `ar` (RTL) + green CI on `main`.

### Ticket `FE-02`: Bidirectional Pairing, 4-Step QR Onboarding & 7-Toggle Permission Matrix UI Slice (`RF-1.1 QR, 1.3, 1.4, RG-2, RG-6`)
- **Blocked By:** `FE-01`, `DOCS-00`, `UI-00a`
- **Required Spec Reading:** `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/05-ui-design-system-and-a11y.md`, `docs/api/openapi.yaml`
- **Reference Images:** `docs/design/references/02-*.png`, `05-*.png`
- **Files:** Create `design_system/permission_toggle_tile.dart`, `features/pairing_permissions/*`, `permissions_screen_test.dart`.
- **Acceptance Criteria:** 8-char code + QR pairing, `"Oui / Non"` mutual confirmation, **7 explicit boolean toggles** (auto-disabling `receivesMissedDoseAlerts` when `canViewMedications` is toggled OFF) + rank `1..5`, instant revocation + green CI on `main`. *(Note: per Week-9 triage order, 8-char code pairing lands first; camera QR onboarding polish slips first if Week 8 is tight.)*

### Ticket `FE-03`: Offline Medications, Ramadan-Safe 64-Slot Rolling Alarms, Pill Icons, Appointments & OEM Device Evidence Slice (`RF-2.1..2.5, §8.3`)
- **Blocked By:** `FE-01`, `DOCS-00`, `UI-00b`
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/05-ui-design-system-and-a11y.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Reference Images:** `docs/design/inspiration/01..02-*.png`, `docs/design/references/03-*.png`, `04-*.png`, `06-*.png`, `07-*.png`
- **Files:** Create `features/medications_doses/{next_medication_slot.dart, ...}` (**registers `nextMedicationSlotProvider` without editing `senior_shell.dart`!**), `features/appointments/*`, **`docs/evidence/FE-03-oem-alarms.md`**, `rolling_64_and_ramadan_alarm_test.dart`.
- **Acceptance Criteria:** Drift offline `"Pris"` / `"Snooze 10m"` (max 2) + pill icons with `✓` badge; `Africa/Casablanca` Ramadan transition test + `≤ 64` iOS slot cap test pass; **`docs/evidence/FE-03-oem-alarms.md` committed with real Android OEM Airplane-mode `< 30s` alarm evidence** + green CI on `main`.

### Ticket `FE-04`: Snug-Style 1-Tap `"Je vais bien"` Check-in (with 10s Non-Blocking Undo) & Calendar UI Slice (`RF-3.1, 3.2`)
- **Blocked By:** `FE-01`, `DOCS-00`, `UI-00b` *(parallel with `FE-03` & `FE-05` — zero `senior_shell.dart` collision!)*
- **Required Spec Reading:** `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/specs/05-ui-design-system-and-a11y.md`
- **Reference Images:** `docs/design/references/03-*.png`, `04-*.png`, `08-*.png`
- **Files:** Create `features/daily_checkin/{daily_checkin_slot.dart, one_tap_checkin_hero_card.dart, checkin_calendar_screen.dart}`, `one_tap_checkin_undo_test.dart` (**registers `dailyCheckinSlotProvider` only!**).
- **Acceptance Criteria:** 1 single tap confirms immediately (online/offline) with zero modals AND displays a `≥ 56dp` **`"Annuler (10s)"`** undo pill calling `DELETE .../checkins/today` when tapped within 10s; zero vertical scroll on Senior Home at `360×800 dp` + green CI on `main`.

### Ticket `FE-05`: Visual Quick Contacts (`tel:`/`wa.me`), 4-Icon Help Requests & Urgent SOS UI Slice (`RF-4.1..4.4`)
- **Blocked By:** `FE-01`, `DOCS-00`, `UI-00b` *(parallel with `FE-03` & `FE-04` — registers `quickContactsSlotProvider` & `assistanceAndVoiceBarSlotProvider` only!)*
- **Required Spec Reading:** `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/specs/05-ui-design-system-and-a11y.md`
- **Reference Images:** `docs/design/references/09-*.png`, `10-*.png`
- **Files:** Create `features/assistance_sos/{quick_contacts_slot.dart, assistance_bar_slot.dart, help_request_screen.dart, urgent_sos_screen.dart}`, `help_and_sos_screen_test.dart`.
- **Acceptance Criteria:** Offline 1-tap `tel:` & `wa.me` contact cards, 4-icon help request (`≤ 3 taps`), SOS with `NonMedicalDisclaimerCard`, Rank-1 call CTA & live `"Youssef s'en occupe"` status + green CI on `main`.

### Ticket `FE-06`: Caregiver Masked Dashboard, Live FCM + SSE Alerts & Real-Phone Closed-App Evidence Slice (`RF-5.1..5.4`) — *WEEK 9 MVP GATE*
- **Blocked By:** `FE-02`, `FE-03`, `FE-04`, `FE-05`, `BE-06`, `UI-00c` *(performs full E2E integration against live `:8080` `BE-06` + real FCM phone test!)*
- **Required Spec Reading:** `docs/specs/04-domain-wellbeing-assistance-and-ops.md`, `docs/specs/05-ui-design-system-and-a11y.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Reference Images:** `docs/design/references/12-*.png`, `13-*.png`, `14-*.png`
- **Files:** Create `features/caregiver_dashboard/*`, `core/alarms/fcm_background_handler.dart`, **`docs/evidence/FE-06-real-phone-fcm.md`**, `caregiver_masked_overview_test.dart`.
- **Acceptance Criteria:**
  - Verified against live `:8080` Spring Boot backend (`BE-06`); renders `"Non partagé — respect de l'espace personnel"` for Khadija; executes `"Je l'appelle"` and `"Je m'en occupe"`.
  - **`docs/evidence/FE-06-real-phone-fcm.md` committed proving real-phone FCM wake-up for SOS & Level-1 Absence Alert while the caregiver app is swiped closed** + green CI on `main`.

---

## Phase 3 — Post-MVP Release (`REL-01` 14-Day Play Closed Test) & Priority `S + C` Extensions (Weeks 10–11)

### Ticket `REL-01`: Production TLS + Daily Backups, CNDP Privacy Policy, Signed Android AAB & Google Play 14-Day Closed Test Launch
- **Blocked By:** `BE-06`, `FE-06` *(MUST start immediately after Week 9 Gate so the mandatory 14-day continuous Google Play closed test completes before Week 12 soutenance!)*
- **Required Spec Reading:** `docs/specs/01-architecture-and-deep-modules.md`, `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Files:**
  - Create: `docker-compose.prod.yml` (enforces `SPRING_PROFILES_ACTIVE=prod`, external `APP_FIELD_ENCRYPTION_KEY`, Nginx TLS 1.3 reverse proxy, and automated daily `pg_dump` backup container + `scripts/verify-backup-restore.sh`), `docs/legal/privacy-policy.html` (bilingual FR/AR CNDP Law 09-08 & Section 3.4 disclaimer), `app/android/key.properties.example` + Gradle env-injected signing config, **`docs/evidence/REL-01-play-closed-test.md`**.
- **Acceptance Criteria:**
  - `docker compose -f docker-compose.prod.yml` refuses startup when `APP_FIELD_ENCRYPTION_KEY` is unset/dev-default, boots cleanly with a real 32-byte key behind Nginx TLS, and passes `verify-backup-restore.sh`.
  - Signed `app-release.aab` builds cleanly, bilingual CNDP privacy policy is live, and Google Play Closed Testing track (`≥ 12` testers, 14-day continuous window) is launched & logged in `docs/evidence/REL-01-play-closed-test.md`.

### Ticket `BE-07`: Caregiver-Approved PIN Reset, Pause Mode & LWW Conflict Revisions Slice + `ExtensionsAccessDeniedTest` (`RF-1.5 [S], 2.6 [S], 3.4 [S]`)
- **Blocked By:** `BE-06`
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`
- **Files:** Create `V203__pin_reset_requests.sql`, `V302__entity_revisions.sql`, LWW `+5m` clock-skew clamp, Pause Mode window suppression, `ConflictAndPauseAndPinResetTest.java`, `ExtensionsAccessDeniedTest.java`.
- **Acceptance Criteria:** Caregiver PIN approval revokes old sessions; Pause Mode suppresses absence alerts; simultaneous edits archive AES-GCM snapshot in `entity_revisions` with `+5m` skew clamp; RBAC test + green CI on `main`.

### Ticket `BE-08`: 7/30-Day Stats, Mood, Custom Alerts, Delivery Retries, 12-Month Retention & Privacy-Blind Admin Slice + `AdminAccessDeniedTest` (`RF-2.7 [C], 3.5 [C], 5.5 [S], 5.6 [C], 6.1 [S], 6.3 [S]`)
- **Blocked By:** `BE-06` *(parallel with `BE-07` & `REL-01`!)*
- **Required Spec Reading:** `docs/specs/02-data-model-security-and-sync.md`, `docs/specs/03-domain-identity-and-schedule.md`, `docs/specs/04-domain-wellbeing-assistance-and-ops.md`
- **Files:** Create `V603__admin_and_retention_indexes.sql`, `StatsController.java`, `AdminConsoleController.java`, `NotificationRetryJob.java`, `DataRetentionCleanupJob.java` (365-day CNDP purge), `AdminBlindnessAndStatsTest.java`, `AdminAccessDeniedTest.java`.
- **Acceptance Criteria:** Permission-masked `/stats?days=7|30`; `ADMIN` receives `403` on all `/seniors/**` clinical/checkin endpoints; exponential retry job + 365-day retention purge verified + green CI on `main`.

### Ticket `FE-07`: Offline FR/AR/Darija Voice Assistant, Non-Blocking Mood, Custom Alerts, Themes & PIN Reset UI Slice (`RF-1.5 [S], 2.7 [C], 3.5 [C], 4.5 [C], §3.2`)
- **Blocked By:** `FE-06`, `BE-07`, `BE-08`, `UI-00b`
- **Reference Images:** `docs/design/references/02-*.png`, `04-*.png`, `08-*.png`, `11-*.png`
- **Files:** Complete `app_ar_MA.arb`, `VoiceAndA11yEngine` 4-intent offline parser, `SeniorVoiceSheet`, `PostCheckinMoodStrip` (beside 10s Undo), Dark & High-Contrast theme switcher, `SeniorPinResetScreen`, tests.
- **Acceptance Criteria:** Offline FR/AR/Darija TTS & STT intents work zero-key; 1-tap check-in remains 1 tap with non-blocking mood + 10s undo; Dark/High-Contrast pass contrast checks + green CI on `main`.

### Ticket `FE-08`: Multi-Senior Switcher, Pause Mode, Conflict Drawer, `98%`-Ring Adherence Reports & Web/Mobile Admin Console Slice (`RF-2.6 [S], 3.4 [S], 5.5 [S], 5.6 [C], 6.1 [S]`)
- **Blocked By:** `FE-06`, `BE-07`, `BE-08`, `UI-00c`
- **Reference Images:** `docs/design/inspiration/01-*.png`, `docs/design/references/12-*.png`, `13-*.png`, `15-*.png`, `16-*.png`
- **Files:** Create `MultiSeniorSwitcher`, `PauseModeSheet`, `ConflictRevisionsDrawer`, `CaregiverPinResetApprovalCard`, `CaregiverAdherenceReportScreen` (`98%` circular ring), `AdminDashboardScreen`, `DevDemoTimeTravelDrawer`, tests.
- **Acceptance Criteria:** Multi-senior switching (`Hajj Ahmed` / `Lalla Fatima`), `98%` adherence ring report, conflict history drawer, responsive Web/Mobile Admin Console, and `dev,demo` clock drawer pass `flutter test` & `flutter build web` + green CI on `main`.

---

## Phase 4 — Aggregated Security/Load QA & Final EMSI Soutenance Dossier (Week 12)

### Ticket `QA-01`: Aggregated Cross-Module Zero-Leak Suite, Newman Contract CI & Dockerized `k6` Load Test (`p95 < 500ms`)
- **Blocked By:** `BE-07`, `BE-08`
- **Required Spec Reading:** `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Files:** Create `ZeroLeakEndToEndSuiteTest.java` (Testcontainers PostgreSQL 16 + live `openapi.yaml` schema conformance verification), `docs/api/aman-senior.postman_collection.json`, `infra/k6/load-test.js`.
- **Acceptance Criteria:** `0` RBAC/IDOR/push-privacy leaks across all modules; JaCoCo service coverage `≥ 70%`; live backend matches `docs/api/openapi.yaml`; Newman `100%` green; `k6` proves `p(95) < 500ms` & `< 1%` error rate + green CI on `main`.

### Ticket `QA-02`: Full-App WCAG 2.2 AA (`200%` Scale, Tap Targets, Contrast), Trilingual RTL & Offline Sync Integration Suite
- **Blocked By:** `FE-07`, `FE-08`
- **Required Spec Reading:** `docs/specs/05-ui-design-system-and-a11y.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Files:** Create `app/test/a11y_rtl/full_app_a11y_and_rtl_suite_test.dart`, `app/integration_test/offline_to_online_journey_test.dart`.
- **Acceptance Criteria:** All screens pass `androidTapTargetGuideline` (`≥ 48dp/64dp`) and `textContrastGuideline` across `Light`/`Dark`/`HighContrast` in `fr`/`ar`/`ar_MA` at `1.0x` and `2.0x` text scale with `0` overflows + green CI on `main`.

### Ticket `DOCS-01`: Final EMSI 5IIR PFA Test Report, Verified Traceability Matrix, User Manual & 5-Scenario Soutenance Playbook
- **Blocked By:** `DOCS-00`, `REL-01`, `QA-01`, `QA-02`
- **Required Spec Reading:** `docs/superpowers/specs/2026-12-19-aman-senior-design.md`, `docs/specs/06-testing-demo-and-pfa-deliverables.md`
- **Files:** Finalize `docs/specs/traceability-matrix.md` (with verified test & CI links), `docs/testing/test-report.md` (JaCoCo, `k6`, OEM alarm & real-phone FCM evidence, 14-day Play closed test summary), `docs/manuals/user-and-ops-manual.md` (5-scenario jury defense script + competitive/freemium report synthesis).
- **Acceptance Criteria:** `100%` `RF-1.1..6.3` & `RG-1..8` traceability verified; clean `docker compose down -v && docker compose up -d` rehearsal of all 5 Soutenance Acceptance Scenarios passes end-to-end + green CI on `main`.
