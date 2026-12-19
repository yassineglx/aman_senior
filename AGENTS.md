# AGENTS.md — Multi-Agent & Two-Developer Engineering Playbook (v2.0)

Welcome, agent. **Aman Senior** is built by **two developers working across different computers and multiple fresh AI agent chat sessions**. Follow every rule below verbatim so concurrent work never collides, claims are atomic, and security/reliability invariants never regress.

---

## 1. Mandatory 6-Step Atomic Boot & Claim Sequence (Every New Session)

1. **Inspect Live Computed Ticket State FIRST (`READY` is computed, NEVER hand-edited!):**
   ```bash
   git checkout main && git pull --rebase origin main
   node scripts/state.mjs status
   ```
   - Also check [`state/blockers.md`](./state/blockers.md) for any unresolved cross-stack contract mismatches.
2. **Pick ONE `READY` Ticket** (or reclaim a stale ticket untouched for `> 48 hours` via `--reclaim-stale`):
   - **Hard Gate Rule:** `WAITING_HUMAN_REVIEW` (`UI-00a`, `UI-00b`, `UI-00c`) is **NOT** `DONE`. However, if a `UI-00x` batch has been waiting `> 24 hours` (`[SLA_EXPIRED_PROVISIONAL_OK]` in `node scripts/state.mjs status`), blocked `FE-*` tickets may proceed in `PROVISIONAL_UI` mode against `Spec 05` tokens.
3. **Atomically Claim & Push Directly to `origin/main` BEFORE Creating Your Branch:**
   ```bash
   node scripts/state.mjs claim <TICKET-ID> <your-name-or-agent-id>
   git add state/tickets/<TICKET-ID>.json state/log.md
   git commit -m "chore(state): claim <TICKET-ID>"
   git push origin main
   ```
   - **If `git push origin main` is REJECTED:** Someone else pushed first! Run `git fetch origin && git reset --hard origin/main` and `node scripts/state.mjs status`. If your teammate claimed `<TICKET-ID>`, pick a different `READY` ticket; if they claimed a *different* ticket, re-run `claim` and `push`.
   - **Stale Claim Rule (48h):** An `IN_PROGRESS` ticket with no branch commits and `claimedAt > 48h` ago can be reclaimed via `node scripts/state.mjs claim <TICKET-ID> <new-owner> --reclaim-stale`.
4. **Create Your Ticket Feature Branch:**
   ```bash
   git checkout -b ticket/<TICKET-ID>-<short-kebab-slug>
   ```
5. **Read ONLY the Authoritative Specs for Your Ticket:**
   - Your ticket's section + `Global Constraints` + `Review Focus` in [`docs/superpowers/plans/2026-12-19-aman-senior-implementation-plan.md`](./docs/superpowers/plans/2026-12-19-aman-senior-implementation-plan.md).
   - [`docs/api/openapi.yaml`](./docs/api/openapi.yaml) whenever implementing or consuming `/api/v1/*`.
   - The exact files listed in your ticket's `specReading` array (`state/tickets/<ID>.json`).
   - **For `UI-00*` and all `FE-*` tickets:** View `docs/design/inspiration/01..02-*.png` AND every PNG listed in your ticket's `uiReferences` under `docs/design/references/`.
6. **Verify & Close Only After Green CI on `main`:**
   - Run local verification commands (§3).
   - Open PR / merge your feature branch to `main` and **confirm GitHub Actions CI (`ci.yml`) is GREEN on `main`**.
   - Only after CI is green (or for `UI-00*`, using `node scripts/state.mjs review <UI-00x>`), mark your single ticket file `DONE`:
     ```bash
     node scripts/state.mjs complete <TICKET-ID> "<1-line summary>"
     git add state/tickets/<TICKET-ID>.json state/log.md state.md
     git commit -m "chore(state): complete <TICKET-ID>" && git push origin main
     ```
   - Notice: `complete` edits **only** `state/tickets/<TICKET-ID>.json` and appends one line to `state/log.md` (`merge=union`), so two parallel closes never conflict!

---

## 2. The 10 Non-Negotiable Architecture, Collision & Safety Rules

1. **Vertical Slices Only & OpenAPI Contract-First Decoupling:**
   - Every ticket is a vertical capability within its stack. `FE-01..FE-05` build and test against `docs/api/openapi.yaml` and the local `:8081` OpenAPI Mock Server (`node scripts/mock-api-server.mjs`) so Frontend never waits on Backend implementation!
2. **Strict Backend / Frontend Ticket Separation & Contract-Mismatch Inbox:**
   - A `BE-*` ticket **NEVER** edits `app/`. An `FE-*` ticket **NEVER** edits `backend/`.
   - If you discover a genuine OpenAPI mismatch, run `node scripts/state.mjs block <TICKET-ID> "<mismatch details>"` (which appends to [`state/blockers.md`](./state/blockers.md)), push, and stop cleanly.
3. **Collision-Free Parallel File Ownership:**
   - **Backend Flyway Ranges (`spring.flyway.out-of-order=true`):** Use ONLY your module's reserved prefix so parallel branches never collide on migration numbers:
     - `V100__` `shared` / baseline · `V200__` `identity` · `V300__` `schedule` · `V400__` `wellbeing` · `V500__` `assistance` · `V600__` `platform`.
   - **Flutter Senior Home Slots:** Never edit `senior_shell.dart` in `FE-03`, `FE-04`, or `FE-05`! Register your isolated widget against `nextMedicationSlotProvider` (`FE-03`), `dailyCheckinSlotProvider` (`FE-04`), or `quickContactsSlotProvider` / `assistanceAndVoiceBarSlotProvider` (`FE-05`) defined in `app/lib/shells/senior_home_slots.dart`.
4. **Few, Deep Modules with Small Public Interfaces (Ousterhout's Principle):**
   - **Backend (`backend/`):** 5 Spring Modulith modules (`identity`, `schedule`, `wellbeing`, `assistance`, `platform`) + `shared`. Expose **only** `<Module>Facade.java`, DTO records, and domain events at module root; `.internal.*` is package-private (`ModulithArchitectureTest` fails the build on violations).
   - **Frontend (`app/`):** 4 deep core engines (`SessionAndApiEngine`, `SyncAndStorageEngine`, `LocalAlarmEngine`, `VoiceAndA11yEngine`) in `app/lib/core/`.
5. **Shift-Left Per-Ticket RBAC Security (`*AccessDeniedTest`):**
   - Every `BE-01..BE-08` ticket MUST ship an automated `*AccessDeniedTest` asserting `401 Unauthenticated`, `403 ADMIN blindness`, `403 Unlinked IDOR`, `403 Missing Permission Flag`, and `403 Revoked Link` on every endpoint it adds.
6. **7 Explicit Permissions, Single `MISSED_DOSE` Owner & CNDP Crypto Fail-Fast:**
   - `care_links` has **7 boolean flags** (including `receives_missed_dose_alerts`, constrained to `FALSE` whenever `can_view_medications = FALSE`) + `escalation_rank (1..5)`.
   - `platform` (`BE-06`) is the **sole owner** of `MISSED_DOSE` alert dispatch; `wellbeing` (`BE-04`) owns strictly daily check-in `ABSENCE` escalation.
   - Push/Email/WhatsApp/SMS payloads **never** include medication names (`RG-5`).
   - Outside `dev`/`demo`/`test`, `EncryptionKeyValidator` MUST abort startup if `APP_FIELD_ENCRYPTION_KEY` is unset or matches the dev placeholder.
7. **Morocco `Africa/Casablanca` Ramadan Timezone Safety:**
   - Never add `+24h` fixed UTC durations for daily schedules! Always resolve `(LocalDate, LocalTime)` per calendar day via `LocalScheduleClock` (`ZonedDateTime` in `Africa/Casablanca`) and `tz.TZDateTime` in Flutter, and test across **Feb–Mar 2027 Ramadan `UTC+1 ↔ UTC+0`** transitions.
8. **Gentle Elderly Simplicity, 1-Tap Check-in + 10s Undo & Dignity Copy:**
   - Follow `docs/specs/05-ui-design-system-and-a11y.md` + `docs/design/inspiration/`: `24dp` rounded airy cards, pill-shape visual icons with `✓`, `98%` circular adherence ring, *"Rassurer vos proches, sans surveillance"* (`fr`/`ar`/`ar_MA`).
   - `"Je vais bien"` confirms in **1 single tap** with zero confirmation modals AND shows a **10-second non-blocking `"Annuler (10s)"` undo pill** (`DELETE /api/v1/seniors/{id}/checkins/today` within 60s) so accidental taps never mask real emergencies.
   - Senior text `≥ 18sp` scalable to `200%` without overflow; targets `≥ 48×48 dp` (`≥ 64 dp` hero); full `RTL` for `ar` & `ar_MA`; normalize `٠..٩` → `0..9`.
9. **Closed-App Safety Alerts & Physical Hardware Evidence Logs:**
   - Phase 2 MVP (`BE-06` / `FE-06`) includes opt-in real FCM (`FIREBASE_ENABLED=true`) + Email & WhatsApp/SMS critical fallbacks so closed caregiver apps still wake up on SOS / Absence alerts.
   - `FE-03`, `FE-06`, and `REL-01` require committed hardware/release evidence logs in `docs/evidence/<TICKET-ID>-*.md`.
10. **Zero-Secret Default Portability:**
    - Fresh clones with zero `.env` or Firebase/WhatsApp keys MUST always compile, boot, and pass automated tests on Windows, macOS, and Linux.

---

## 3. Cross-OS Verification Commands

| Task | Windows (`pwsh`) | macOS / Linux (`bash` / `zsh`) |
|---|---|---|
| **Check Live Ticket DAG (`READY` / `STALE`)** | `node scripts/state.mjs status` | `node scripts/state.mjs status` |
| **Run `:8081` OpenAPI Mock Server (No Docker/Java needed!)** | `node scripts/mock-api-server.mjs` | `node scripts/mock-api-server.mjs` |
| **Start Full Docker Stack (Postgres + Mailpit + Mock + API)** | `docker compose up -d` | `docker compose up -d` |
| **Run Backend Tests + ArchUnit (Works with or without Docker!)** | `cd backend; .\mvnw.cmd test` | `cd backend && ./mvnw test` |
| **Run Flutter Static Analysis & Tests** | `cd app; flutter analyze; flutter test` | `cd app && flutter analyze && flutter test` |
| **Run Flutter App Against `:8081` Mock Server** | `cd app; flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8081` | `cd app && flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8081` |
| **Run Flutter on Physical Phone (LAN)** | `cd app; flutter run --dart-define=API_BASE_URL=http://<PC_LAN_IP>:8080` | `cd app && flutter run --dart-define=API_BASE_URL=http://<PC_LAN_IP>:8080` |
