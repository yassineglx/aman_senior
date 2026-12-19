# Aman Senior — Master Technical & Functional Design Specification

**Document Version:** 1.0  
**Date:** 2026-12-19  
**Academic Context:** EMSI — 5IIR (DDSI) — Projet de Fin d'Année (PFA)  
**Advisor:** Dr Samiya Qanoune  
**Status:** Draft (Pending Human Partner Approval)

---

## 1. Intent and the Why

Moroccan seniors living alone or managing daily routines face three recurring challenges with existing digital health and family apps:
1. **Unreliable or online-only reminders** that fail when mobile data drops.
2. **Complex, low-contrast, French/English-only interfaces** built for younger caregivers rather than elderly users who read Arabic, speak Moroccan Darija, or need large touch targets and voice readout.
3. **All-or-nothing family tracking** that strips seniors of dignity and privacy instead of letting them decide what each relative can see.

**Aman Senior** solves this as an accessible, consent-first daily assistance and family coordination platform built around three non-negotiable commitments:
1. **Offline reminder reliability:** A senior never misses a scheduled medication or appointment reminder, even without internet connectivity.
2. **Fast, structured family escalation:** Linked caregivers are alerted quickly when a daily check-in is missed or when the senior triggers an assistance request or SOS, with structured acknowledgment (`"Je m'en occupe"` / `"Je l'appelle"`) to eliminate family panic or duplicate calls.
3. **Granular senior-controlled privacy ("Reassurance, not surveillance"):** Inspired by *KinStatus* and *SafePing*, every caregiver link starts with zero data permissions (`"Rassurer vos proches, sans surveillance"` / `"طمأنينة بلا مراقبة"`); the senior explicitly toggles **7 independent boolean permissions** (including a dedicated `receives_missed_dose_alerts` flag constrained by `can_view_medications`) plus an escalation rank (`1..5`) per caregiver and can revoke access instantaneously (`CNDP Law 09-08`).

In addition, this repository is engineered for **two developers collaborating across different machines using fresh AI coding agent sessions**, requiring zero external secrets to boot locally, strict deep-module boundaries, OpenAPI contract-first decoupling (`DOCS-00` + `:8081` mock server), and conflict-free per-ticket state files (`state/tickets/<ID>.json` queried via `node scripts/state.mjs`).

### 1.1 Competitive Landscape & Business Model (EMSI PFA Report Context — Section 13 Étape 1–2)
Existing market apps address only **one isolated slice** of elderly daily life:
- **1-Tap Check-in Apps (*Snug*, *OneTap Safe*, *KinStatus*, *SafePing*, *AllsOK*):** Excel at radical 1-tap check-in simplicity, *"reassurance, not surveillance"* framing, and contact alerts via WhatsApp/email (*AllsOK*), typically using a **freemium business model** (e.g., *Snug* free core check-in + `$12.50/month` paid *Dispatch* human-escalation tier). However, none manage daily medications, medical appointments, or structured family task coordination, and none support Arabic RTL or Moroccan Darija.
- **Medication Trackers (*Medisafe*):** Excel at gentle visual pill-form icons, airy rounded cards, and clean circular adherence rings (referenced in `docs/design/inspiration/`), **but** overwhelm seniors with clinical drug-interaction screens, lack 1-tap daily wellbeing escalation, lack SOS/help requests, and offer no per-relative consent toggles.
- **Aman Senior's White Space:** The first platform uniting **(1) medications, appointments, 1-tap check-in, help requests, and SOS in one gentle senior-first app**, **(2) senior-controlled per-relative permissions**, and **(3) native Arabic (RTL), Moroccan Darija, and Morocco-suited WhatsApp/SMS/Email alert fallbacks** — backed by a local-market **Freemium model** (Free core family app + optional `49–99 MAD/month` *Aman Plus* tier for automated carrier WhatsApp/SMS alerts, printable adherence reports, and tele-assistance dispatch).

---

## 2. Goals, Non-Goals, and Anti-Goals

### 2.1 Goals (Full M + S + C Scope)
We commit to **100% of the EMSI Cahier des Charges v2.0** (`Priority M` mandatory MVP, `Priority S` desirable, and `Priority C` extensions) across **4 unified Phases**, gated by a **hard Week 9 Phase 2 (Priority-M) freeze** and an explicit de-scoping triage order if Week 8–9 tightens:
- **Measurable Usability & Accessibility:** Novice senior completes core tasks (view reminder, confirm dose, daily `"Je vais bien"` check-in) in `< 2 minutes` and `≤ 3 taps`; `≥ 18sp` text scalable to `200%`; `≥ 48dp` (`≥ 56dp` primary) touch targets; WCAG 2.2 AA (`≥ 4.5:1`) Light, Dark, and High-Contrast themes; full **French (`fr` LTR)**, **Standard Arabic (`ar` RTL)**, and **Arabic-script Moroccan Darija (`ar_MA` RTL)**.
- **Measurable Reliability & Performance:** `≥ 99%` of local reminders fire within `< 30 seconds` of scheduled time offline; API `p95 < 500 ms` under `k6` load; absence alert reaches rank-1 caregiver within `< 2 minutes` after deadline + grace window.
- **Measurable Security & Privacy:** `0` unauthorized read/write leaks in automated access-control tests; Argon2id hashing; 15-minute JWT + rotating refresh tokens; AES-256-GCM encryption at rest for sensitive strings (medication names, dosage notes, appointment motifs); lock-screen push notifications masked (`RG-5`); privacy-blind Admin Console (`RF-6.1`).
- **Smart & Extended Capabilities (`S` + `C`):** Multi-senior switcher (`RF-5.5`), Pause Mode (`RF-3.4`), PIN reset validated by linked caregiver (`RF-1.5`), LWW conflict resolution with revision history (`RF-2.6`), notification delivery retry tracking (`RF-6.3`) with **Morocco-ready Email + WhatsApp/SMS fallback channels (`Section 14`)**, offline TTS voice readout & deterministic multilingual voice commands (`RF-4.5`), 7/30-day adherence & check-in circular progress ring + weekly summary (`RF-5.6`), non-blocking post-tap mood check-in (`RF-3.5`), visual medication form icons (`TABLET_ROUND`, `CAPSULE`, `INHALER`, etc.), and custom reminder ringtones/intervals (`RF-2.7`).
- **Zero-Friction Portability ("Run on Any Computer"):** One command (`docker compose up -d`) starts PostgreSQL, Mailpit (local email inbox), and the Spring Boot API with zero cloud credentials, automatic SSE real-time push fallback when Firebase keys are absent, synthetic Moroccan personas (`RG-8`), and a `dev,demo` time-travel API for instant escalation demos during the PFA jury defense.

### 2.2 Non-Goals (Out of Scope per Section 3.3)
- Clinical diagnosis, medical prescription validation, drug-interaction checking, or decision support.
- Hardware wearable integration or automatic fall-detection sensors.
- Direct integration with hospitals, pharmacies, or public emergency services (SAMU/Police) — SOS alerts chosen family caregivers only, backed by a mandatory first-launch & settings legal disclaimer (`Section 3.4`).
- Real medical records or real patient PII during development, testing, or jury demonstration (`RG-8`).

### 2.3 Anti-Goals (Failure Conditions Even If Code "Works")
- **Shallow pass-through layer bloat:** Creating dozens of micro-packages and 1-to-1 pass-through interfaces where a single feature touches 15 files. We enforce **a few deep modules with small public interfaces**.
- **Mixed FE + BE tickets:** Coupling Flutter UI work and Spring Boot backend work inside the same implementation ticket.
- **Secret-gated local startup:** Failing to compile, boot, or run tests on a fresh laptop because `google-services.json`, Firebase service accounts, SMTP credentials, or paid AI API keys are missing.
- **Client-side permission filtering:** Sending unauthorized senior data over HTTP and hiding it only in Flutter UI (`RF-5.4` and `RG-1` mandate strict server-side omission).
- **Improvised Frontend UI:** Implementing any `FE-*` feature screen without consulting `docs/specs/05-ui-design-system-and-a11y.md` and the approved reference PNGs in `docs/design/references/`.

---

## 3. Constraints

1. **Tech Stack Mandate:**
   - **Backend:** Java 21, Spring Boot 3.4.x, Spring Modulith (enforced via ArchUnit), Spring Security (JWT + custom `CarePermissionEvaluator`), Spring Data JPA, PostgreSQL 16 + Flyway, `@Scheduled` + PostgreSQL ShedLock, Argon2id, AES-256-GCM field encryption, `springdoc-openapi`, Testcontainers, Dockerized `k6`.
   - **Frontend (Unified Client):** Single Flutter (Dart 3.x) codebase targeting **Android, iOS, and Web** across 3 role-gated shells (`SeniorShell`, `CaregiverShell`, `AdminConsoleShell`), using `Riverpod`, `Drift` (SQLite on mobile, WASM/IndexedDB on Web), `Dio`, `flutter_secure_storage`, `flutter_local_notifications`, `firebase_messaging` (wrapped behind dual-mode SSE fallback), `flutter_tts`, `speech_to_text`, and `intl`.
2. **Regulatory & Legal Compliance:** Moroccan CNDP Law 09-08 (explicit registration consent, purpose minimization, 12-month retention policy, `GET /api/v1/users/me/export`, `DELETE /api/v1/users/me` anonymization/erasure) + mandatory non-medical/non-emergency disclaimer (`Section 3.4`).
3. **Device OS Constraints (`Section 8.3`):**
   - **Android:** Exact alarm permission (`SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM`) + interactive OEM battery-optimization guidance screen (Samsung, Xiaomi, Oppo, Huawei).
   - **iOS:** Hard OS limit of 64 pending local notifications — solved via a deterministic **7-day rolling notification window** refreshed on app launch, foregrounding, and schedule sync.
4. **Multi-Agent, 2-Person Workflow Constraints:**
   - `state.md` at repo root is the single source of truth ledger read first by every fresh agent session.
   - Cross-OS line-ending safety enforced via `.gitattributes` (`LF` everywhere except `.bat`/`.ps1`) so Windows and macOS/Linux machines never corrupt Flyway SQL checksums or `mvnw`.

---

## 4. Architectural Approaches Considered

### Approach A (Selected): 5 Deep Backend Modules + 4 Deep Flutter Engines + Domain-Partitioned Spec Suite
- **Backend (`backend/`):** Modular monolith organized into **5 deep Spring Modulith modules** (`identity`, `schedule`, `wellbeing`, `assistance`, `platform`). Each module hides its JPA entities, repositories, and state-machine internals as package-private types and exposes **only one public Facade interface, immutable DTOs, and domain events**. ArchUnit fails `mvn test` on any cross-module internal import.
- **Frontend (`app/`):** Single Flutter app built on **4 deep infrastructure engines** (`SyncAndStorageEngine`, `LocalAlarmEngine`, `VoiceAndA11yEngine`, `SessionAndApiEngine`) with small Dart interfaces, consumed by thin vertical feature slices inside `SeniorShell`, `CaregiverShell`, and `AdminConsoleShell`.
- **Specs:** This master spec indexes **6 focused domain spec files** (`docs/specs/01..06-*.md`, ~200–350 lines each) so each fresh agent reads only `state.md` + the 1–2 spec files required for its vertical ticket.
- **Why chosen:** Directly satisfies John Ousterhout's deep-module principle, guarantees offline reminder reliability, prevents multi-agent merge collisions, and keeps per-session LLM context sharp.

### Approach B (Rejected): Per-Feature 4-Layer Micro-Modules + Monolithic Spec File
- Splits every feature into `domain/`, `application/`, `infrastructure/`, `presentation/` across 12+ micro-modules and stores all requirements in a single ~2,500-line spec.
- **Why rejected:** Multiplies shallow pass-through mappers/interfaces (violating our deep-module rule) and bloats every fresh agent's context window.

### Approach C (Rejected): Thin Cache Client + Server-Driven Reminders
- Server computes and pushes all reminders; Flutter only caches last-seen JSON responses.
- **Why rejected:** Fails offline reminder delivery (`< 30s` at `99%` offline) and cannot satisfy iOS 7-day local scheduling or offline check-in/dose confirmation.

---

## 5. Locked Technical Decisions & Builder Boundaries

### 5.1 Decisions Locked with Human Partner
| Area | Decision |
|---|---|
| Functional Scope | All **M + S + C** requirements in PDF; **Week 9** is strict Priority-M freeze |
| Client Packaging | Single Flutter codebase (`Android`, `iOS`, `Web`) with 3 role shells (`SENIOR`, `PROCHE`, `ADMIN`) |
| Flutter State & Offline DB | `Riverpod` + `Drift` (SQLite native / WASM Web) |
| Backend Architecture | Spring Boot 3.4 (Java 21) + **Spring Modulith** (5 deep modules enforced by ArchUnit) |
| Jobs, Crypto & Load Test | `@Scheduled` + PostgreSQL **ShedLock**; **Argon2id**; **AES-256-GCM** JPA `AttributeConverter`; Dockerized **k6** |
| Local DX, Safety Push & Demo | Zero-secret `docker compose up` (Postgres + Mailpit + OpenAPI Mock `:8081` + Backend `:8080`), **opt-in real FCM (`FIREBASE_ENABLED=true`) + Email/WhatsApp/SMS critical fallback delivered in Phase 2 MVP (`BE-06`/`FE-06`)** alongside SSE default, plus `dev,demo` **Time-Travel clock** |
| Production Crypto & Release | `EncryptionKeyValidator` refuses startup outside `dev`/`demo`/`test` if `APP_FIELD_ENCRYPTION_KEY` is missing or uses dev default; dedicated `REL-01` ticket right after Week 9 covers signed AAB/APK, CNDP privacy policy, TLS + daily Postgres backups, and Google Play's **14-day continuous closed test** |
| Morocco Ramadan Clock Safety | All daily schedules & escalations resolve `(LocalDate, LocalTime)` per day via IANA `Africa/Casablanca` `ZonedDateTime` / `tz` rules (never `+24h` fixed UTC increments) and pass explicit **Feb/Mar 2027 Ramadan `UTC+1 ↔ UTC+0`** transition tests |
| UI Reference Workflow | Split into 3 partial human-review batches (`UI-00a` screens `01,02,05`; `UI-00b` senior screens; `UI-00c` caregiver/admin screens) with a **24h review SLA** so `FE-01` starts immediately once `UI-00a` is reviewed |
| Ticket & Concurrency Model | Conflict-free `state/tickets/<ID>.json` + computed `READY` via `node scripts/state.mjs`, atomic claim committed & pushed to `main` first (48h stale reclaim), `merge=union` on `state/log.md` & `state/blockers.md`, OpenAPI-first `FE-*` decoupling (`DOCS-00`), per-ticket RBAC tests, and **green CI on `main` required for `DONE`** |

### 5.2 Explicit Calls Settled in This Design
1. **Deterministic Offline Dose Identification:** `DoseEvent` instances are uniquely keyed by `(medication_id, scheduled_at_utc)` with deterministic UUIDv5/composite uniqueness, ensuring offline client materialization and server materialization never create duplicate dose rows during sync.
2. **Phone Auth & PIN Reset without Paid SMS Gateway:** Caregivers verify via email (captured locally in **Mailpit** at `http://localhost:8025`); Seniors authenticate via phone + 4–6 digit PIN (or QR pairing `RF-1.1`) without requiring a paid third-party SMS OTP provider, and recover forgotten PINs via linked-caregiver in-app approval (`RF-1.5`).
3. **Web Graceful Degradation for Native Alarms:** On Flutter Web (used for `AdminConsoleShell`, desktop `CaregiverShell`, and rapid local preview), `LocalAlarmEngine` switches cleanly from OS `flutter_local_notifications` exact alarms to an in-app foreground scheduler + browser/SSE toast banner behind the exact same Dart interface.
4. **Strict Phase 2 (Week 9 Priority-M) Milestone Slicing & Triage Order:** Phase 2 vertical slices (`BE-01..06`, `FE-01..06`) deliver all `Priority M` requirements (including opt-in real FCM + Email/WhatsApp/SMS critical alert fallback in `BE-06`/`FE-06` and 10-second non-blocking `"Annuler"` undo on 1-tap check-in). If schedule pressure hits in Week 8, the pre-agreed slip order to Phase 3 is: *(1) camera QR assisted senior onboarding (keeping 8-char code pairing in MVP), (2) caregiver remote schedule CRUD UI (keeping senior CRUD + caregiver masked dashboard in MVP), (3) secondary appointment filter polish*.
5. **Dedicated 7th Permission `receives_missed_dose_alerts` & Single Alert Owner (`RG-1`, `RF-5.4`):** `care_links` defines 7 explicit boolean flags (`receives_missed_dose_alerts` automatically forced `FALSE` whenever `can_view_medications = FALSE`). `schedule` (`BE-03`) detects missed doses and emits `DoseMissedEvent`; `platform` (`BE-06`) is the **sole owner** of dispatching `MISSED_DOSE` alerts (`wellbeing` / `BE-04` owns strictly daily check-in `ABSENCE` escalation).
6. **Collision-Free Parallel Development:** Backend modules use disjoint Flyway version ranges (`V100__` baseline, `V200__` identity, `V300__` schedule, `V400__` wellbeing, `V500__` assistance, `V600__` platform) with `spring.flyway.out-of-order=true`; Flutter `SeniorShell` (`FE-00`) exposes 4 isolated Riverpod slot providers (`nextMedicationSlotProvider`, `dailyCheckinSlotProvider`, `quickContactsSlotProvider`, `assistanceBarSlotProvider`) so `FE-03`, `FE-04`, and `FE-05` never edit the same shell file.
6. **Bidirectional Pairing & 4-Step Assisted QR Onboarding (`RF-1.1`, `RF-1.3`, `Section 11`):** `invitations.senior_id` is nullable with optional `prefill_senior_json`, allowing both Senior-generated pairing codes and Caregiver-generated assisted onboarding QRs before the senior account exists.

### 5.3 What Is Left to the Implementing Agent (Builder Freedom)
- Internal package-private helper class breakdown inside each of the 5 backend modules and 4 Flutter engines, provided public Facade signatures, ArchUnit rules, and OpenAPI contracts are respected.
- Exact SQL index naming beyond the mandated composite indexes in `02-data-model-security-and-sync.md`.
- Visual micro-animations and chart styling details (`fl_chart` configuration for `RF-5.6`), provided touch targets, WCAG contrast ratios, RTL mirroring, and `docs/design/references/` layouts are matched.

---

## 6. Modular Specification Index

Every ticket in `state.md` and the implementation plan specifies which of the following domain specs a fresh agent MUST read before writing code:

1. **[01-architecture-and-deep-modules.md](../../specs/01-architecture-and-deep-modules.md)** — Monorepo layout, 5 Backend Spring Modulith deep modules & Java Facade contracts, 4 Flutter Deep Engine Dart contracts, Dual-mode FCM/SSE architecture, Mailpit, and `TimeProvider` time-travel design.
2. **[02-data-model-security-and-sync.md](../../specs/02-data-model-security-and-sync.md)** — Complete PostgreSQL/Flyway DDL design, AES-256-GCM encrypted columns, Drift offline schema & `outbox_mutations`, JWT/Argon2id/PIN security, 6-boolean + rank `CareLink` server-side filtering (`RG-1..RG-8`), CNDP 09-08 compliance, and LWW conflict sync (`RF-2.6`).
3. **[03-domain-identity-and-schedule.md](../../specs/03-domain-identity-and-schedule.md)** — Functional & `/api/v1` REST contracts for Module 1 (Auth, Profiles, Pairing, Permissions, PIN Recovery, Consent/Export/Erase) and Module 2 (Medications, Recurrence, `DoseEvent` state machine, Appointments, Conflict History, Custom Alerts, 7/30-day Adherence Stats).
4. **[04-domain-wellbeing-assistance-and-ops.md](../../specs/04-domain-wellbeing-assistance-and-ops.md)** — Functional & `/api/v1` REST contracts for Module 3 (Daily Check-in, Mood, Pause Mode, Absence Escalation Engine), Module 4 (Visual Contacts, Help Requests, SOS, Offline Voice TTS/STT), Module 5 (Caregiver Dashboard, Multi-Senior, Notification Center), and Module 6 (Privacy-Blind Admin Console, Audit Log, Delivery Retries, `dev,demo` Simulation & Moroccan Seed Data).
5. **[05-ui-design-system-and-a11y.md](../../specs/05-ui-design-system-and-a11y.md)** — Senior-first UX laws, WCAG 2.2 AA Light/Dark/High-Contrast tokens, FR/AR/Darija RTL typography & localization rules, component contracts, and the complete `UI-00` reference PNG screen manifest (`docs/design/references/`).
6. **[06-testing-demo-and-pfa-deliverables.md](../../specs/06-testing-demo-and-pfa-deliverables.md)** — Automated test suites (70%+ unit, Testcontainers, zero-leak RBAC/IDOR security suite, Newman CI, Flutter widget/RTL/a11y, `k6` performance), Android/iOS device verification (`Section 8.3`), and EMSI 5IIR PFA deliverables & soutenance acceptance script (`Section 15`).
