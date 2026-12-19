# Spec 01 — System Architecture, Monorepo Layout & Deep Modules

## 1. Monorepo Directory Structure

```text
aman_senior/
├── state.md                          # Human-readable state guide & live generated snapshot (DO NOT hand-edit READY)
├── state/
│   ├── tickets/                      # Authoritative 1-JSON-file-per-ticket state (zero merge conflicts!)
│   ├── log.md                        # Append-only session history (git merge=union)
│   └── blockers.md                   # Contract mismatch & cross-stack escalation inbox (git merge=union)
├── scripts/
│   ├── state.mjs                     # Zero-dep CLI: computes READY/BLOCKED/STALE, claims & closes tickets
│   └── mock-api-server.mjs           # Zero-dep OpenAPI (:8081) mock server decoupling FE-* from BE-*
├── AGENTS.md                         # Universal AI agent & 2-developer collaboration rules
├── CLAUDE.md                         # Thin pointer to AGENTS.md & state.md
├── README.md                         # Project overview & zero-secret cross-OS quickstart
├── docker-compose.yml                # One-command stack: PostgreSQL 16 + Mailpit + Backend API
├── .env.example                      # Committed safe defaults (runs out-of-the-box without secrets)
├── .gitattributes                    # Enforces LF line endings across Windows/macOS/Linux
├── .editorconfig                     # Consistent UTF-8, 2/4-space indentation across IDEs
├── docs/
│   ├── superpowers/
│   │   ├── specs/                    # Master design specification
│   │   └── plans/                    # Master vertical-slice ticket implementation plan
│   ├── specs/                        # Domain-partitioned specs (01..06) referenced by tickets
│   ├── design/
│   │   └── references/               # UI-00 approved screen PNGs (mandatory for FE-* tickets)
│   ├── uml/                          # PlantUML / Mermaid source for EMSI PFA Dossier de Conception
│   └── api/                          # Exported OpenAPI v3 JSON/YAML + Postman/Newman collection
├── infra/
│   ├── nginx/                        # Optional TLS reverse proxy config for production/demo
│   └── k6/                           # Dockerized k6 load-testing scripts (p95 < 500ms)
├── backend/                          # Spring Boot 3.4 (Java 21) Modular Monolith
│   ├── Dockerfile                    # Multi-stage JDK 21 build (zero local Java needed via Docker)
│   ├── mvnw & mvnw.cmd               # Pinned Maven Wrapper
│   ├── pom.xml
│   └── src/
│       ├── main/java/ma/emsi/amansenior/
│       │   ├── AmanSeniorApplication.java
│       │   ├── shared/               # Open shared kernel: Clock/TimeProvider, Crypto, Error RFC7807, Security Principal, Domain Events
│       │   ├── identity/             # Deep Module 1: Auth, Profiles, CareLinks, Permissions, CNDP
│       │   ├── schedule/             # Deep Module 2: Medications, DoseEvents, Appointments, Conflicts, Stats
│       │   ├── wellbeing/            # Deep Module 3: Daily Check-ins, Mood, Pause Mode, Escalation Engine
│       │   ├── assistance/           # Deep Module 4: Quick Contacts, Help Requests, Urgent SOS
│       │   └── platform/             # Deep Module 5: FCM/SSE Push, Retries, AuditLog, Admin, Demo Seed/Clock
│       ├── main/resources/
│       │   ├── application.yml
│       │   ├── application-dev.yml
│       │   ├── application-demo.yml
│       │   └── db/migration/         # Flyway versioned SQL migrations (V1__...sql)
│       └── test/java/ma/emsi/amansenior/
│           ├── ModulithArchitectureTest.java  # Fails build if deep-module boundaries are violated
│           └── ...
└── app/                              # Unified Flutter (Dart 3.x) App — Android, iOS, Web
    ├── pubspec.yaml
    ├── l10n.yaml                     # ARB localization config: fr (LTR), ar (RTL), ar_MA (Darija RTL)
    └── lib/
        ├── main.dart
        ├── core/                     # 4 Deep Infrastructure Engines (small public interfaces)
        │   ├── session/              # Engine 1: SessionAndApiEngine (Dio, JWT refresh, secure storage)
        │   ├── storage_sync/         # Engine 2: SyncAndStorageEngine (Drift SQLite/WASM + Outbox + LWW)
        │   ├── alarms/               # Engine 3: LocalAlarmEngine (Exact alarms, iOS 64-slot, SSE Web)
        │   └── voice_a11y/           # Engine 4: VoiceAndA11yEngine (TTS, STT intents, Themes, Font scale)
        ├── design_system/            # Shared accessible widgets (SeniorBigButton, ConsentBanner, YesNoModal)
        ├── shells/                   # Role-gated top-level navigation shells
        │   ├── senior_shell.dart     # 1-goal/screen + persistent Home button + zero-scroll dashboard
        │   ├── caregiver_shell.dart  # Multi-senior switcher + permission-aware overview + alerts inbox
        │   └── admin_shell.dart      # Responsive Web/Mobile privacy-blind operations console
        └── features/                 # Thin vertical UI slices consuming the 4 core engines
            ├── onboarding_auth/
            ├── pairing_permissions/
            ├── medications_doses/
            ├── appointments/
            ├── daily_checkin/
            ├── assistance_sos/
            ├── caregiver_dashboard/
            └── admin_console/
```

---

## 2. Philosophy: Few, Deep Modules with Small Interfaces

To enable fresh AI agents to implement tickets cleanly without breaking sibling features, both backend and frontend enforce **John Ousterhout's Deep Module rule**:
- A **deep module** encapsulates complex stateful invariants (encryption, token rotation, recurrence math, escalation timers, iOS 64-notification windowing, offline outbox replay) behind **1 concise public interface**.
- **Prohibited:** Creating shallow pass-through wrappers, exposing JPA `@Entity` classes across Spring Modulith packages, or importing Drift table generated row classes directly into Flutter screen widgets.

---

## 3. Backend Deep Modules (`Spring Modulith` + `ArchUnit`)

Every top-level module under `ma.emsi.amansenior.<module>` has:
- Public root package (`ma.emsi.amansenior.<module>`): Contains **only** `<Module>Facade.java`, immutable request/response record DTOs, and published Spring Modulith domain event records.
- Package-private `internal` sub-package (`ma.emsi.amansenior.<module>.internal`): Contains REST `@RestController`s, JPA `@Entity` classes, Spring Data repositories, schedulers, and domain services. **Spring Modulith's `ApplicationModules.of(AmanSeniorApplication.class).verify()` runs in CI and rejects any cross-module import of `.internal.*`.**

### 3.1 `shared` (`@ApplicationModule(type = OPEN)`)
Small cross-cutting primitives only:
- `TimeProvider` & `LocalScheduleClock`: Wraps `java.time.Clock` and resolves Moroccan wall-clock times per day via `ZonedDateTime.of(localDate, localTime, ZoneId.of("Africa/Casablanca"))` so **Ramadan `UTC+1 ↔ UTC+0` clock shifts** (e.g., Feb–Mar 2027) never drift scheduled doses or check-in deadlines by 1 hour. In `dev,demo` and tests, supports offset fast-forwarding (`advanceBy(Duration)`).
- `SensitiveStringConverter` & `EncryptionKeyValidator`: JPA `AttributeConverter<String, String>` performing authenticated **AES-256-GCM** encryption with random 12-byte IV per value using `APP_FIELD_ENCRYPTION_KEY`. **Fail-Fast Production Rule:** `EncryptionKeyValidator` aborts application startup if active profiles exclude `dev`/`demo`/`test` and `APP_FIELD_ENCRYPTION_KEY` is unset, `< 32 bytes`, or matches the dev placeholder key.
- **Disjoint Flyway Module Prefix Rule:** `spring.flyway.out-of-order=true` with reserved module ranges (`V100__` shared/shedlock, `V200__` `identity`, `V300__` `schedule`, `V400__` `wellbeing`, `V500__` `assistance`, `V600__` `platform`) so parallel `BE-03`, `BE-04`, and `BE-05` branches never collide on migration numbers.
- `AuthenticatedPrincipal` & `@CurrentActor`: Carries `(userId, role, activeDeviceId)`.
- `ApiProblemExceptionHandler`: Uniform RFC 7807 `ProblemDetail` JSON errors with machine-readable `errorCode`.

### 3.2 `identity` Deep Module
- **Owns:** `users`, `refresh_tokens`, `care_links`, `invitations`, `pin_reset_requests`, `consent_records`.
- **Hides:** Argon2id password/PIN hashing, 5-attempt progressive lockout (`1m, 5m, 15m, 60m`), 15-min JWT minting + rotating refresh token reuse detection, 8-char / QR single-use 24h invitation lifecycle, `RG-2` max-5-active-caregivers invariant, caregiver-approved PIN recovery (`RF-1.5`), and CNDP data export/anonymization (`RF-1.6`).
- **Public Facade (`IdentityFacade`):**
  - `SeniorProfileView getSeniorProfile(UUID seniorId)`
  - `void assertAccess(UUID actorId, Role actorRole, UUID targetSeniorId, CarePermission requiredPermission)` — throws `ForbiddenAccessException` if no `ACTIF` link or flag is `false` (`RG-1`).
  - `Set<CarePermission> getGrantedPermissions(UUID caregiverId, UUID seniorId)`
  - `List<EscalationRecipientDto> getActiveRecipientsForAlert(UUID seniorId, AlertRecipientFilter filter)` — returns active linked caregivers ordered by `escalation_rank ASC`.
- **Published Events:** `CareLinkChangedEvent`, `UserAccountAnonymizedEvent`, `SecurityAuditEvent`.

### 3.3 `schedule` Deep Module
- **Owns:** `medications`, `dose_events`, `appointments`, `entity_revisions`.
- **Hides:** Recurrence expansion (`DAILY`, `SPECIFIC_DAYS`, `INTERVAL_HOURS`), deterministic `(medication_id, scheduled_at_utc)` `DoseEvent` materialization, `DoseEvent` state machine (`PLANIFIÉE → NOTIFIÉE → PRISE | REPORTÉE [max 2×10m] | MANQUÉE [+60m grace]`), `RG-3` single missed-transition guarantee, `RF-2.6` LWW conflict detection + revision archiving, and 7/30-day adherence aggregation (`RF-5.6`).
- **Public Facade (`ScheduleFacade`):**
  - `SeniorTodayScheduleSummary getTodaySummaryForCaregiver(UUID seniorId, Set<CarePermission> permissions)` — omits unauthorized fields at service layer (`RF-5.4`).
  - `AdherenceStatsDto getAdherenceStats(UUID seniorId, int days)`
  - `Map<String, Object> exportSeniorScheduleData(UUID seniorId)` (for CNDP `RF-1.6` export).
- **Published Events:** `DoseMissedEvent`, `ScheduleModifiedByCaregiverEvent`, `ScheduleConflictResolvedEvent`.

### 3.4 `wellbeing` Deep Module
- **Owns:** `daily_checkins`, `wellbeing_settings` (window, deadline, grace minutes, `pause_until`), `alert_cases`.
- **Hides:** `Africa/Casablanca` (or senior profile timezone) daily check-in window evaluation, Pause Mode suppression (`RF-3.4`), mood recording (`RF-3.5`), ShedLock-protected 1-minute escalation tick (`deadline + 30m → rank 1; +20m → rank 2; +20m → remaining`), `RG-4` unique daily absence chain `(senior_id, local_date)` & instant escalation halt upon `"Je l'appelle"` acknowledgment.
- **Public Facade (`WellbeingFacade`):**
  - `TodayCheckinStatusDto getTodayStatus(UUID seniorId)`
  - `CheckinRegularityStatsDto getRegularityStats(UUID seniorId, int days)`
  - `void runEscalationEvaluationTick()` (invoked by `@Scheduled` and callable by `dev,demo` simulator).
- **Published Events:** `EscalationStepTriggeredEvent`, `AlertCaseAcknowledgedEvent`, `AlertCaseResolvedEvent`.

### 3.5 `assistance` Deep Module
- **Owns:** `assistance_requests`.
- **Hides:** Quick contact projection from active `CareLink`s (`RF-4.1`), structured help request state machine (`ENVOYÉE → VUE → ACCEPTÉE → TERMINÉE | ANNULÉE`, `RF-4.4`), and Urgent SOS high-priority broadcast (`RF-4.3`).
- **Public Facade (`AssistanceFacade`):**
  - `List<OpenAssistanceSummaryDto> getActiveRequestsForSenior(UUID seniorId)`
- **Published Events:** `AssistanceRequestedEvent`, `SosTriggeredEvent`, `AssistanceStatusUpdatedEvent`.

### 3.6 `platform` Deep Module
- **Owns:** `notifications`, `outbound_fallback_messages`, `device_tokens`, `audit_logs`, `shedlock`.
- **Hides:** Multi-channel Alert Transport:
  1. Primary Push (`FcmPushAdapter` when `FIREBASE_ENABLED=true`, `SseAndLogPushAdapter` out-of-the-box when `false`),
  2. Email Alert Fallback (delivered to **Mailpit** locally or SMTP in prod for critical `ABSENCE_ALERT` / `SOS_URGENT`),
  3. Morocco-suited **WhatsApp & SMS Fallback Adapter (`Section 14`)**: defaults to zero-secret `MockWhatsAppSmsAdapter` storing inspectable messages in `outbound_fallback_messages` (`GET /api/v1/dev/outbound-messages`), and switches cleanly via `.env` (`MESSAGING_FALLBACK_PROVIDER=meta_whatsapp|twilio_sms`) when carrier credentials are provided.
  Also hides `RG-5` lock-screen payload sanitization (never leaks medication names in push/SMS/WhatsApp title or body), exponential retry + fallback escalation job (`RF-6.3`), append-only `AuditLog` listener (`RF-6.2`), privacy-blind Admin Console metrics & account blocking (`RF-6.1` — zero joins or SELECTs on medication/checkin/appointment tables!), and `dev,demo` synthetic Moroccan data seeder + clock controller.
- **Public Facade (`PlatformFacade`):**
  - `void dispatchNotification(NotificationCommand cmd)`
  - `void recordAudit(AuditEntryCommand cmd)`

---

## 4. Frontend Deep Engines (`app/lib/core/`)

### 4.1 `SessionAndApiEngine`
- **Public Interface:** `AuthSessionState` stream (`Unauthenticated`, `Authenticated(role, profile, disclaimerAccepted)`), `requestJson()`, `acceptLegalDisclaimer()`, `logout()`.
- **Hides:** Dio interceptors, 15-min JWT expiry pre-flight check, single-flight rotating refresh token call, `flutter_secure_storage` persistence, automatic `Idempotency-Key` header injection, and RFC 7807 localized error mapping.

### 4.2 `SyncAndStorageEngine`
- **Public Interface:** Reactive typed domain streams (`watchTodayMedications()`, `watchAppointments()`, `watchCheckinStatus()`, `watchCaregiverOverview()`) + offline-safe command methods (`enqueueMutation(SyncMutation)`), `syncNow()`, and `watchSyncHealth()`.
- **Hides:** Drift SQLite (`NativeDatabase` on Android/iOS) and Web WASM (`WasmDatabase` on Web), FIFO `outbox_mutations` replay on connectivity recovery (`connectivity_plus`), server delta pull (`?updatedSince=`), and `RF-2.6` conflict banner surfacing.

### 4.3 `LocalAlarmEngine`
- **Public Interface:** `reconcileRollingSchedule(List<LocalReminderSlot> next7Days)`, `onNotificationActionStream` (`TAKEN`, `SNOOZE_10M`), `checkDeviceAlarmHealth()`.
- **Hides:** `flutter_local_notifications` setup, Android `SCHEDULE_EXACT_ALARM` permission check & OEM battery-saver detector (`Samsung/Xiaomi/Huawei/Oppo`), iOS **64-notification cap** enforcement (sorts upcoming slots over a 7-day rolling window and schedules the nearest `≤ 60` slots + 4 daily check-in reminders, refreshing on every app resume/action), custom ringtones (`RF-2.7`), and Web foreground timer + SSE toast fallback.

### 4.4 `VoiceAndA11yEngine`
- **Public Interface:** `speakReminder(LocalizedUtterance)`, `listenForVoiceIntent()` → `SeniorVoiceIntent` (`NEXT_MEDICATION`, `CONFIRM_CHECKIN`, `CALL_CONTACT(name)`, `OPEN_HELP`), `ThemeAccessibilityController` (Locale `fr`/`ar`/`ar_MA`, Theme `light`/`dark`/`highContrast`, FontScale `1.0..2.0`).
- **Hides:** `flutter_tts` locale fallback (`ar-MA` → `ar-SA` → `ar`, `fr-FR`), `speech_to_text` microphone lifecycle, deterministic keyword/phrase normalization across French, Arabic, and Arabic-script Darija, and haptic/sound confirmation cues (`Section 11`).

---

## 5. "Run on Any Computer" & Zero-Secret Execution Modes

| Mode | Command | What Runs | Needs Local JDK 21? | Needs Firebase/SMTP Keys? |
|---|---|---|---|---|
| **Full Docker Backend (Best for FE dev / new laptop)** | `docker compose up -d` | PostgreSQL `5432`, Mailpit `8025`/`1025`, Spring Boot API `8080` (`dev,demo`) | **No** | **No** (SSE push + Mailpit active) |
| **Hybrid Backend Hot-Reload (Best for BE dev)** | `docker compose up -d postgres mailpit` then `./mvnw spring-boot:run` | Postgres & Mailpit in Docker; Spring Boot native on `:8080` | Yes (JDK 21) | **No** |
| **Flutter Client (Web / Emulator / Physical Phone)** | `flutter run -d chrome` or `flutter run --dart-define=API_BASE_URL=...` | Full 3-shell UI connected to `:8080` | No (Flutter SDK) | **No** |
| **Production-Like Real FCM Test** | Set `FIREBASE_ENABLED=true` + drop service account path in `.env` | Activates real Firebase Admin SDK + Android/iOS FCM tokens | Optional | Yes (optional `.env` override) |
