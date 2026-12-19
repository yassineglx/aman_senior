# Spec 06 — Testing Strategy, Device Reliability & EMSI PFA Deliverables

Covers **Sections 7, 8.3, 12, 14, and 15** of the EMSI 5IIR Cahier des Charges v2.0.

---

## 1. Automated Verification Pyramid (`Section 12`)

Every ticket in `state.md` MUST pass its applicable automated test gates before an agent marks it `DONE`.

### 1.1 Architecture & Deep-Module Boundary Gate (`backend/`)
- **`ModulithArchitectureTest`:** Executes `ApplicationModules.of(AmanSeniorApplication.class).verify()`. Fails immediately if any module accesses another module's `.internal.*` classes or introduces cyclic dependencies.

### 1.2 Backend Unit Tests (`≥ 70%` Service Coverage + Morocco Ramadan Clock Shift — `Section 7 & 12`)
- JUnit 5 + Mockito + deterministic `MutableTimeProvider`:
  - **Morocco `Africa/Casablanca` Ramadan Transition Suite:** Verifies daily recurrence slot generation and check-in deadline evaluation across Morocco's **Ramadan `UTC+1 → UTC+0` fall-back and `UTC+0 → UTC+1` spring-forward transitions (Feb–Mar 2027)** so an `08:00` medication or `11:00` check-in deadline never drifts by 1 hour when pre-computed across a 7-day rolling window, and keeps container/JDK `tzdata` current.
  - `DoseEvent` state machine transitions (enforcing max 2 snoozes and `RG-3` single `MANQUEE` transition).
  - Absence escalation engine (`deadline + 30m → Rank 1`, `+20m → Rank 2`, `+20m → All`, Pause Mode suppression `RF-3.4`, instant stop on `"Je l'appelle"` `RG-4`, 10s check-in undo).
  - `CarePermissionEvaluator` matrix across all 7 boolean permission flags + `escalation_rank (1..5)` and link states (`EN_ATTENTE`, `ACTIF`, `REVOQUE`).
  - AES-256-GCM `SensitiveStringConverter` round-trip & **`EncryptionKeyValidator` production fail-fast startup rejection** when dev key is used outside `dev`/`demo`/`test`.

### 1.3 Shift-Left Per-Ticket RBAC Tests & Aggregated Zero-Leak Security Suite (`Section 2.2 & 12`)
- **Shift-Left Mandate:** Every individual `BE-01..BE-08` ticket MUST ship its own `*AccessDeniedTest` proving `401 Unauthenticated`, `403 ADMIN blindness`, `403 Unlinked IDOR`, `403 Missing Permission Flag`, and `403 Revoked Link` on every endpoint introduced in that ticket, AND pass **green GitHub Actions CI on `main`** before marking `DONE`.
- `QA-01` aggregates and extends these with cross-module Testcontainers PostgreSQL 16 scenarios:
  - **Mandatory Zero-Leak Access Control Suite (`0` failures tolerated):**
    1. Caregiver A linked to Senior 1 attempts `GET/PUT/POST/DELETE` on Senior 2 (`IDOR`) → `403 Forbidden`.
    2. Caregiver linked with `can_view_checkins=true, can_view_medications=false` calls `/overview`, `/medications`, `/doses`, `/stats` → medication data is completely absent from HTTP JSON payload (`RF-5.4`).
    3. Senior revokes `CareLink` → Caregiver's next request with an unexpired 15m JWT fails immediately with `403 Forbidden` (`RG-6`).
    4. Expired (`> 24h`) or already-used 8-char invitation code → `410 Gone` (`RG-2`).
    5. Replaying an already-rotated refresh token or logged-out refresh token → `401 Unauthorized` + full token family revocation.
    6. `ADMIN` user attempts to call `/seniors/{id}/medications`, `/doses`, `/checkins`, or `/export` → `403 Forbidden` (`RF-6.1`).
    7. Push notification `safe_push_title` and `safe_push_body` assertions verify **zero plaintext medication names** appear in any notification row (`RG-5`).

### 1.4 OpenAPI Contract & Postman/Newman CI (`Section 8.2 & 12`)
- `springdoc-openapi` exposes `/v3/api-docs` and `/swagger-ui.html`.
- `docs/api/aman-senior.postman_collection.json` runs headlessly via `npx newman run` in GitHub Actions CI against the Docker Compose stack.

### 1.5 Flutter Widget, Offline Sync, Accessibility & RTL Tests (`app/`)
- **Core Engine Unit Tests:** Drift in-memory database tests verifying offline `outbox_mutations` queuing, `RF-2.6` conflict detection, iOS `≤ 64` notification window capping (`Section 8.3`), and FR/AR/Darija voice intent parsing (`RF-4.5`).
- **Accessibility & RTL Golden/Widget Suite:**
  - Pumps key `SeniorShell` screens in `Locale('fr')`, `Locale('ar')`, and `Locale('ar', 'MA')` at both `1.0x` and **`2.0x` text scale**, asserting:
    - Zero `RenderFlex overflowed` exceptions.
    - All interactive widgets meet `≥ 48×48 dp` (`≥ 56 dp` primary senior actions) via Flutter `AccessibilityGuideline` matchers (`androidTapTargetGuideline`, `textContrastGuideline`).
    - `Directionality.of(context) == TextDirection.rtl` for `ar` and `ar_MA`.

### 1.6 Performance Load Testing (`Section 7 & 12`)
- `infra/k6/load-test.js` runnable on any OS via `docker run --rm -i --network host grafana/k6 run - <infra/k6/load-test.js`:
  - Simulates 50 concurrent seniors & caregivers hitting `/auth/login`, `/seniors/{id}/checkins`, `/doses/taken`, and `/caregiver/seniors/{id}/overview`.
  - **Pass Threshold:** `http_req_duration` **`p(95) < 500ms`** and error rate `< 1%`.

---

## 2. Mobile Device Reliability & Physical Hardware Evidence Logs (`Section 8.3`)

Unit tests alone cannot prove OEM background alarm survival or closed-app push wakeup. The following physical-device evidence logs in `docs/evidence/` are mandatory parts of Definition of Done:
1. **`docs/evidence/FE-03-oem-alarms.md` (`FE-03` DoD):** Manual device test matrix recording scheduled vs actual trigger timestamps (`< 30s` drift in Airplane Mode) on at least one aggressive Android OEM (`Xiaomi/Redmi`, `Samsung`, `Huawei`, or `Oppo`) plus exact-alarm & OEM battery guide verification and iOS/simulator `≤ 64` rolling slot dump.
2. **`docs/evidence/FE-06-real-phone-fcm.md` (`FE-06` DoD):** Physical phone verification with `FIREBASE_ENABLED=true` proving that an Urgent SOS and a Level-1 Absence Alert wake the caregiver's phone lock screen (`RG-5` masked) when the Flutter app is **completely swiped away / closed**.
3. **`docs/evidence/REL-01-play-closed-test.md` (`REL-01` DoD):** Signed release AAB upload, hosted CNDP privacy policy URL, production TLS + daily Postgres backup restore test, and **Day-1 start of Google Play's 14-day continuous closed test** immediately following Week 9.

---

## 3. Official Requirements Priority Reference (`M` / `S` / `C` & `RG-1..RG-8`)

Because the external Cahier des Charges PDF is not checked into Git, fresh agents use this authoritative priority table to respect the **Week 9 Priority-M freeze**:

- **Priority `M` (Mandatory MVP — Milestone 1, Weeks 1–9):**
  - **Module 1:** `RF-1.1` (Auth/PIN/QR/JWT/Lockout), `RF-1.2` (Profiles), `RF-1.3` (8-char/QR 24h invite + mutual confirmation, max 5), `RF-1.4` (6 permission toggles OFF by default + rank + audit), `RF-1.6` (CNDP consent, JSON export, account anonymization/deletion), `Section 3.4` (Non-medical/SOS disclaimer).
  - **Module 2:** `RF-2.1` (Medications + caregiver-edit senior notice), `RF-2.2` (Medical appointments), `RF-2.3` (Local notifications with `"Pris"` / `"Snooze 10m"`), `RF-2.4` (`DoseEvent` state machine + max 2 snoozes + `+60m` `MANQUEE`), `RF-2.5` (Weekly/status chronological history).
  - **Module 3:** `RF-3.1` (`"Je vais bien"` daily check-in + configurable window/deadline), `RF-3.2` (Check-in history & calendar), `RF-3.3` (`Africa/Casablanca` absence escalation `+30m` Rank 1 → `+20m` Rank 2 → All + `"Je l'appelle"` ack/resolve).
  - **Module 4:** `RF-4.1` (Visual 1-tap contact cards), `RF-4.2` (4-icon assistance requests), `RF-4.3` (Urgent SOS + Rank-1 direct call CTA), `RF-4.4` (`ENVOYEE → VUE → ACCEPTEE → TERMINEE | ANNULEE`).
  - **Module 5 & 6:** `RF-5.1` (Today synthesis card), `RF-5.2` (Authorized schedule overview), `RF-5.3` (Real-time notification center), `RF-5.4` (Strict server-side permission omission), `RF-6.2` (Security & consent audit log), Bilingual `fr` (LTR) + `ar` (RTL) + Light theme (`4.5:1+`, `18sp+` to `200%`, `48dp`/`56dp+`).
- **Priority `S` (Desirable — Milestone 2, Weeks 10–11):**
  - `RF-1.5` (Caregiver-approved PIN recovery), `RF-2.6` (LWW simultaneous-edit conflict resolution + `entity_revisions` history), `RF-3.4` (Pause Mode with end date), `RF-5.5` (Multi-senior switcher), `RF-6.1` (Privacy-blind Admin Console), `RF-6.3` (Notification delivery tracking + retries).
- **Priority `C` (Extensions — Milestone 2, Weeks 10–11):**
  - `RF-2.7` (Custom ringtone, repeat & snooze duration), `RF-3.5` (Optional 3-icon mood indicator), `RF-4.5` (Offline TTS readout & simple voice commands), `RF-5.6` (7/30-day adherence & check-in charts + weekly summary), `Section 3.2` (Arabic-script Moroccan Darija `ar_MA`, Dark theme, WCAG AAA High-Contrast theme).
- **Management Rules (`RG-1..RG-8` — Enforced from Milestone 1):**
  - `RG-1` Zero caregiver access without `ACTIF` link + matching permission (`MISSED_DOSE` requires `can_view_medications AND receives_absence_alerts`).
  - `RG-2` Max 5 `ACTIF` caregivers per senior; 8-char invite single-use, 24h expiry.
  - `RG-3` `DoseEvent` transitions to `MANQUEE` only after grace period, once and only once.
  - `RG-4` Max 1 absence alert chain per senior per local day; `"Je l'appelle"` acknowledgment halts escalation immediately.
  - `RG-5` Lock-screen push payloads never expose medication names or clinical motifs.
  - `RG-6` Link revocation terminates access and notifications immediately; history remains visible to senior alone.
  - `RG-7` All timestamps stored in UTC (`TIMESTAMPTZ`) and rendered in user timezone.
  - `RG-8` Exclusively synthetic/fictional data used in development, tests, and jury demonstrations.

---

## 4. EMSI 5IIR PFA Deliverables & Soutenance Acceptance Checklist (`Section 15`)

### 3.1 Required Academic & Technical Artifacts (`Section 15.1`)
| # | Deliverable | Repository Path |
|---|---|---|
| 1 | Cahier des charges validé + Requirements Traceability Matrix (`RF`/`RG` → Ticket → Test) | `docs/specs/traceability-matrix.md` |
| 2 | Dossier de conception: UML (Use Case, Class, Sequence, State Diagrams), MCD/MLD & OpenAPI v3 | `docs/uml/` & `docs/api/openapi.yaml` |
| 3 | Maquettes UI/UX & reference prototypes (Senior, Caregiver, Admin) | `docs/design/references/` |
| 4 | Structured, documented source code (Flutter + Spring Boot) + CI pipeline | `app/`, `backend/`, `.github/workflows/ci.yml` |
| 5 | Reproducible Docker Compose demo environment with synthetic Moroccan data (`RG-8`) | `docker-compose.yml` + `README.md` |
| 6 | Automated & Usability Test Report (functional, RBAC security, a11y, RTL, `k6` load) | `docs/testing/test-report.md` |
| 7 | User Manual & Technical / OpenAPI Documentation | `docs/manuals/user-and-ops-manual.md` |

### 3.2 Five Live Soutenance Acceptance Scenarios (`Section 15.2`)
The final verification ticket (`QA-03`) validates all 5 end-to-end jury demonstration scenarios with synthetic data:
1. **Offline Reminder & Check-in Flow:** Senior pairs with Caregiver via 8-char/QR code, toggles specific permissions ON, enables Airplane Mode (offline), receives local medication alarm within `< 30s`, confirms `"Pris"`, taps `"Je vais bien"`, reconnects, and syncs seamlessly to the server.
2. **Absence Escalation Chain:** Using `dev,demo` clock advance (`+35m` past 11:00 deadline), Rank-1 caregiver receives absence alert in `< 2 min`; advancing `+20m` escalates to Rank-2 caregiver; Rank-2 taps `"Je l'appelle"` (halting escalation) and resolves the alert.
3. **Assistance Request & Urgent SOS Lifecycle:** Senior sends `"Courses"` request and triggers `"SOS"`; caregivers receive high-priority alert; Caregiver 1 taps `"Je m'en occupe"` (`ACCEPTEE`, visible to Caregiver 2 & Senior), then marks `TERMINEE`.
4. **Zero-Leak Permission Filtering:** Caregiver Khadija (`can_view_checkins=true, can_view_medications=false`) views Senior Hajj Ahmed's dashboard — check-in appears, medications are completely masked at the API level, and the automated RBAC security test suite passes with `0` failures.
5. **Multilingual RTL/LTR & Accessibility:** Live switch between French (`LTR`), Standard Arabic (`RTL`), and Moroccan Darija (`RTL`) with `flutter_tts` voice readout, High-Contrast theme, and `200%` font scaling without layout breakage.
