# Aman Senior — Maturity, Caregiver Medication Forms & Real-Phone Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close every remaining product, UX, and real-phone gap in Aman Senior — starting with a complete Caregiver & Senior Medication/Appointment management & description form — and bring the application to full production-ready PFA maturity (`REL-01` / `DOCS-01` ready).

**Architecture:** The Spring Boot 3.4 Modulith backend already persists encrypted medication descriptions (`optionalNote`), 7 visual pill/device icons, multi-time/multi-day schedules, start/end dates, grace/snooze settings, LWW conflict versioning (`PUT`/`DELETE`), appointments, wellbeing settings, and CNDP account controls. This plan extends the backend summary payload minimally where fields were omitted (without violating `RG-1` or `RG-5`), builds dedicated Flutter forms and detail screens with real date/time pickers and `MedicationFormIcon` previews, wires native Android actions (`url_launcher` for `tel:`/`wa.me`, real QR rendering, real next-medication voice lookup), completes FR/AR/Darija parity and profile/check-in settings, and captures real-phone verification evidence on the Pixel 7.

**Tech Stack:** Spring Boot 3.4 (Java 21, Spring Modulith, AES-256-GCM field encryption), Flutter 3.50 (Dart 3.14, Riverpod, Dio, `flutter_local_notifications`, `flutter_tts`, `speech_to_text`, `url_launcher`, `qr_flutter`), Node 24 cross-OS launcher (`scripts/start-aman.mjs`).

**Spec:**
- `docs/specs/01-product-requirements.md` (RF-1..RF-7, RG-1..RG-8)
- `docs/specs/03-api-contract-and-sync.md` & `docs/api/openapi.yaml`
- `docs/specs/05-ui-design-system-and-a11y.md` & `docs/design/references/12..15-*.png`

## Global Constraints

- **Strict Zero-Leak Privacy (`RG-1`, `RF-5.4`):** Caregivers without `can_view_medications` NEVER receive `upcomingMedications` or `todayDosesSummary`; caregivers without `can_edit_reminders` receive `403` on any `POST`/`PUT`/`DELETE` medication or appointment mutation; `ADMIN` remains 100% blind to personal/health data.
- **No Medication Names in External Alerts (`RG-5`):** Push, FCM, Email, WhatsApp, and SMS payloads MUST NEVER contain medication names, `dosageNote`, `optionalNote`, or appointment `motif`.
- **Morocco `Africa/Casablanca` Ramadan Timezone Safety:** Resolve all daily medication times and appointment local wall-clock formatting through `LocalScheduleClock` / `CasablancaScheduleCalculator` (never fixed `+24h` UTC offsets).
- **Accessibility & Elderly Simplicity (`Spec 05`):** Senior text `≥ 18sp`, scalable to `200%` without overflow; touch targets `≥ 48×48 dp` (`≥ 64 dp` primary hero); full `RTL` support for `ar` and `ar_MA`; Eastern Arabic-Indic digit normalization (`٠..٩` → `0..9`); dignity copy (*"Rassurer vos proches, sans surveillance"*).
- **Zero-Secret Default Portability:** Fresh clones with zero `.env` or external API keys must compile, pass `.\mvnw.cmd verify`, `flutter analyze`, `flutter test`, and `node --test`.
- **Backend/Frontend Commit Discipline:** Keep commits focused, green on local verification, and never fabricate physical-device evidence logs (`docs/evidence/*.md`).

## Review Focus

1. **Permission-gated Caregiver Editing (`canEditReminders = false`, e.g. Khadija or Youssef on Lalla Fatima):** Opening a senior's medications when `canEditReminders` is `false` MUST disable/hide edit/create/delete controls and display a gentle explanation (*"Demandez au senior d'activer 'Modifier les rappels' dans Mes proches"*), never throwing an unhandled `403` crash.
2. **Invalid or Empty Schedule Inputs on the Medication Form:** Submitting with blank medication name, zero selected reminder times, `endDate < startDate`, or `SPECIFIC_DAYS` with zero days selected MUST show inline French/Arabic validation feedback and block the API call.
3. **Concurrent LWW Edit Conflict (`conflictDetected = true`):** Updating a medication with a stale `expectedVersion` must preserve the server's LWW decision, display a clear non-blocking banner with a direct button to open `ConflictRevisionsDrawer`, and refresh the medication list.
4. **Empty / Loading States & No Hardcoded Demo Strings:** A newly registered senior with 0 medications MUST see an honest empty state (and voice response *"Aucun médicament planifié"*), NEVER hardcoded `"Simvastatine"`.
5. **Native `tel:` / `wa.me` Launch Fallback in Web, Tests & Emulators Without Phone/WhatsApp:** Calling `launchExternalContactUri` in headless widget tests or devices without WhatsApp installed MUST fall back gracefully to copying the URI + SnackBar without throwing a `MissingPluginException` or `PlatformException`.

---

## Phase A — Commit Pending Android & Launcher Fixes (Housekeeping)

### Task 1: Commit Android Cross-Drive Fix & Auto-Phone Launcher + Wire Tests into CI

**Files:**
- Modify: `.github/workflows/ci.yml`
- Already modified (ready to commit): `app/android/gradle.properties`, `scripts/start-aman.mjs`, `scripts/start-aman.test.mjs`

**Interfaces:**
- Consumes: `scripts/start-aman.mjs` exports (`parseArgs`, `parseAdbDevices`, `resolveAndroidApiUrl`).
- Produces: CI coverage for `scripts/start-aman.test.mjs` on every push.

- [ ] **Step 1: Add `node --test scripts/start-aman.test.mjs` to `.github/workflows/ci.yml`**

In `.github/workflows/ci.yml` right after `node --test scripts/serve-web.test.mjs`, add:
```yaml
          node --test scripts/start-aman.test.mjs
```

- [ ] **Step 2: Run local launcher & script test suite**

Run: `node --check scripts/start-aman.mjs && node --test scripts/state.test.mjs scripts/mock-api-server.test.mjs scripts/serve-web.test.mjs scripts/start-aman.test.mjs`
Expected: `pass 10`, `fail 0`.

- [ ] **Step 3: Commit & push**

```bash
git add app/android/gradle.properties scripts/start-aman.mjs scripts/start-aman.test.mjs .github/workflows/ci.yml
git commit -m "feat(launcher): auto-detect & deploy Android APK on connected phone and fix cross-drive Kotlin build"
```

---

## Phase B — Rich Caregiver & Senior Medication/Appointment Management (Answers User's Core Gap)

### Task 2: Enrich Backend Caregiver Medication Summary & Preserve Zero-Leak

**Files:**
- Modify: `backend/src/main/java/ma/emsi/amansenior/schedule/internal/DefaultScheduleFacade.java:69-83`
- Modify: `backend/src/main/java/ma/emsi/amansenior/platform/internal/MoroccanSyntheticDataSeeder.java:100-115`
- Test: `backend/src/test/java/ma/emsi/amansenior/platform/PlatformOverviewAccessDeniedTest.java` (or existing overview test — check exact filename before editing)

**Interfaces:**
- Produces: `listActiveMedicationsSummary(UUID seniorId)` includes `optionalNote`, `frequencyType`, `daysOfWeek`, `intervalHours`, `startDate`, `endDate`, `graceMinutes`, `snoozeMinutes`, `notifyCaregiversOnMissed`, `version` in each medication map (ONLY returned when `canViewMedications == true` in `CaregiverDashboardController`).

- [ ] **Step 1: Write failing backend integration test**

Assert that:
- For **Youssef** (`canViewMedications = true`), `GET /api/v1/caregiver/seniors/{ahmedId}/overview` includes `optionalNote`, `frequencyType`, `timesOfDay`, `startDate`, `graceMinutes`, `snoozeMinutes`, `notifyCaregiversOnMissed`, and `version` inside `upcomingMedications[0]`.
- For **Khadija** (`canViewMedications = false`), `upcomingMedications` and `optionalNote` are completely absent from the JSON body (`RG-1`).

- [ ] **Step 2: Run Maven test to verify failure**

Run: `cd backend && .\mvnw.cmd test -Dtest=*Overview*`
Expected: FAIL because `optionalNote` / `frequencyType` / `version` are not yet included in `listActiveMedicationsSummary`.

- [ ] **Step 3: Update `DefaultScheduleFacade.listActiveMedicationsSummary` and seed realistic `optionalNote` descriptions**

In `DefaultScheduleFacade.java`, add `optionalNote`, `frequencyType`, `daysOfWeek`, `intervalHours`, `startDate`, `endDate`, `graceMinutes`, `snoozeMinutes`, `notifyCaregiversOnMissed`, and `version` to the map built from `MedicationDto`.
In `MoroccanSyntheticDataSeeder.java`, populate `optional_note_enc` for *Simvastatine* (`"Prendre le soir avec un grand verre d'eau après le repas. Éviter le jus de pamplemousse."`) and *Salbutamol Inhalateur* (`"Agiter avant usage. Rincer la bouche après inhalation."`).

- [ ] **Step 4: Run full backend verification**

Run: `cd backend && .\mvnw.cmd test`
Expected: All tests pass, `ModulithArchitectureTest` passes, zero-leak assertions pass.

- [ ] **Step 5: Commit**

```bash
git add backend/src/main/java/ma/emsi/amansenior/schedule/internal/DefaultScheduleFacade.java backend/src/main/java/ma/emsi/amansenior/platform/internal/MoroccanSyntheticDataSeeder.java backend/src/test/
git commit -m "feat(schedule): include encrypted medication instructions and schedule metadata in caregiver overview"
```

---

### Task 3: Full Medication & Appointment CRUD in `ScheduleRepository`

**Files:**
- Modify: `app/lib/features/medications_doses/schedule_repository.dart`
- Test: `app/test/features/medications_doses/medications_and_ramadan_test.dart`

**Interfaces:**
- Produces on `MedicationModel`: `optionalNote`, `frequencyType`, `daysOfWeek`, `intervalHours`, `startDate`, `endDate`, `graceMinutes`, `snoozeMinutes`, `notifyCaregiversOnMissed`, `version`, `conflictDetected`.
- Produces on `AppointmentModel`: `remindOffsetsMinutes`, `lastModifiedByCaregiver`, `version`, `conflictDetected`.
- Produces on `ScheduleRepository`:
  - `Future<MedicationModel> createMedication(AuthSessionState session, String seniorId, MedicationUpsertInput input)`
  - `Future<MedicationModel> updateMedication(AuthSessionState session, String medicationId, MedicationUpsertInput input, {int? expectedVersion})`
  - `Future<void> deleteMedication(AuthSessionState session, String medicationId)`
  - `Future<AppointmentModel> createAppointment(AuthSessionState session, String seniorId, AppointmentUpsertInput input)`
  - `Future<AppointmentModel> updateAppointment(AuthSessionState session, String appointmentId, AppointmentUpsertInput input, {int? expectedVersion})`
  - `Future<void> cancelAppointment(AuthSessionState session, String appointmentId)`

- [ ] **Step 1: Write failing unit tests for `MedicationModel` / `MedicationUpsertInput` serialization**

Assert `MedicationModel.fromJson` parses `optionalNote`, `frequencyType`, `daysOfWeek`, `startDate`, `endDate`, `graceMinutes`, `snoozeMinutes`, `notifyCaregiversOnMissed`, `version`, and `conflictDetected`; assert `MedicationUpsertInput.toCreateJson()` and `toUpdateJson(expectedVersion: 2)` serialize all fields cleanly and normalize Arabic digits in times (`٠٨:٠٠` → `08:00`).

- [ ] **Step 2: Run Flutter test to verify failure**

Run: `cd app && flutter test test/features/medications_doses/medications_and_ramadan_test.dart`
Expected: FAIL with missing types/fields.

- [ ] **Step 3: Implement rich models and CRUD methods in `schedule_repository.dart`**

Add `MedicationUpsertInput` and `AppointmentUpsertInput` value objects, extend `MedicationModel` and `AppointmentModel`, and implement `POST`/`PUT`/`DELETE` methods against `/api/v1/seniors/{id}/medications`, `/api/v1/medications/{id}`, `/api/v1/seniors/{id}/appointments`, and `/api/v1/appointments/{id}` (sending `expectedVersion` + `clientUpdatedAt` on `PUT`).

- [ ] **Step 4: Run Flutter analyze & test**

Run: `cd app && flutter analyze && flutter test test/features/medications_doses/medications_and_ramadan_test.dart`
Expected: 0 analyzer issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/medications_doses/schedule_repository.dart app/test/features/medications_doses/medications_and_ramadan_test.dart
git commit -m "feat(app): add full medication and appointment CRUD models to ScheduleRepository"
```

---

### Task 4: Rich Caregiver & Senior Medication Form + Appointment Form + Management Screen

**Files:**
- Create: `app/lib/features/medications_doses/medication_form_screen.dart`
- Create: `app/lib/features/medications_doses/appointment_form_screen.dart`
- Create: `app/lib/features/caregiver_dashboard/caregiver_schedule_management_screen.dart`
- Modify: `app/lib/features/caregiver_dashboard/caregiver_overview_screen.dart`
- Modify: `app/lib/features/caregiver_dashboard/caregiver_extensions_sheet.dart`
- Test: `app/test/features/caregiver_dashboard/caregiver_medication_form_test.dart`

**Interfaces:**
- Consumes: `ScheduleRepository` CRUD methods from Task 3, `MedicationFormIcon`, `BinaryConfirmDialog`, `ConflictRevisionsDrawer`.
- Produces:
  - `MedicationFormScreen({required String seniorId, MedicationModel? existing})` — full screen (not cramped bottom sheet) with:
    1. **Nom du médicament** (required, e.g. *Simvastatine*)
    2. **Dosage / Quantité** (e.g. *5 mg — 1 comprimé*)
    3. **Instructions détaillées pour le senior (`optionalNote`)** — multi-line field describing *how & when* to take it (*"Après le repas avec un verre d'eau — éviter le pamplemousse"*) + subtle CNDP AES-256-GCM encryption hint
    4. **Forme visuelle** — all 7 icons rendered with `MedicationFormIcon` (`Comprimé rond`, `Comprimé ovale`, `Gélule`, `Inhalateur`, `Gouttes`, `Injection`, `Patch`) + FR/AR labels
    5. **Fréquence** — `Tous les jours` (`DAILY`), `Jours précis` (`SPECIFIC_DAYS` with Lun–Dim chips), `Toutes les X heures` (`INTERVAL_HOURS`)
    6. **Horaires de prise** — interactive time chips (`08:00`, `20:00`) with real `showTimePicker` `+ Ajouter un horaire` and remove `×`
    7. **Durée du traitement** — `Date de début` & optional `Date de fin` via `showDatePicker`
    8. **Paramètres de rappel** — délai avant alerte d'oubli (`graceMinutes`: 30 / 60 / 90 min), report (`snoozeMinutes`: 5 / 10 / 15 min), switch `Alerter les proches si oubli` (`notifyCaregiversOnMissed`)
    9. **Delete/Archive** button (when editing existing) gated by `BinaryConfirmDialog`
    10. Inline validation (Review Focus #2) + LWW conflict banner linking to `ConflictRevisionsDrawer` (Review Focus #3)
  - `AppointmentFormScreen({required String seniorId, AppointmentModel? existing})` — real `showDatePicker` + `showTimePicker`, motif, lieu/clinique, reminder offset chips (`24h avant`, `2h avant`, `30 min avant`), status selector (`PLANIFIE`, `HONORE`, `ANNULE`) when editing.
  - `CaregiverScheduleManagementScreen({required String seniorId, required String seniorName, required bool canEditReminders, required bool canViewMedications, required bool canViewAppointments})` — dedicated tabbed screen (`Médicaments` | `Rendez-vous`) showing full medication descriptions (`optionalNote`), form icons, schedules, Edit/Delete/History buttons (or gentle locked banner when `canEditReminders == false`, Review Focus #1), and `+ Ajouter un médicament` / `+ Ajouter un RDV` FABs.

- [ ] **Step 1: Write failing widget tests in `app/test/features/caregiver_dashboard/caregiver_medication_form_test.dart`**

Cover all 4 behaviors:
1. Validation rejects blank name or `endDate < startDate` without calling repository.
2. Filling name, dosage, `optionalNote` description, selecting `INHALER` visual form, adding a second time `20:00`, choosing `SPECIFIC_DAYS` (Mon/Wed/Fri), and tapping Save submits the full payload to `ScheduleRepository.createMedication`.
3. `CaregiverScheduleManagementScreen` with `canEditReminders: false` renders the medications read-only with the gentle permission explanation banner and zero active Add/Edit/Delete buttons (Review Focus #1).
4. `CaregiverOverviewScreen` displays the real appointment `motif` (fixing the `a['title'] ?? a['doctorName']` bug!) and formatted `Africa/Casablanca` date/time, plus a prominent **"Gérer les médicaments & RDV"** button.

- [ ] **Step 2: Run test to verify failure**

Run: `cd app && flutter test test/features/caregiver_dashboard/caregiver_medication_form_test.dart`
Expected: FAIL because the new screens do not exist yet.

- [ ] **Step 3: Implement `MedicationFormScreen`, `AppointmentFormScreen`, `CaregiverScheduleManagementScreen`, and update `CaregiverOverviewScreen`**

- Build the 3 focused screens with full FR/AR copy and WCAG 2.2 AA tap targets (`≥ 48dp`).
- Fix `CaregiverOverviewScreen`:
  - Fix `_AppointmentsSummaryCard` to display `a['motif']` + formatted Casablanca date/time + `a['location']`.
  - Show `optionalNote` preview and `MedicationFormIcon` in `_MedicationsSummaryCard`.
  - Add a clear **"Médicaments & RDV"** button (and keep quick **"+ Médicament"** when `canEditReminders == true`, or a helpful locked pill when `false` explaining that the senior controls editing permission).
  - Show an active **Pause Mode banner** when `overview.pauseStatus?['active'] == true` with a button to edit or end the pause (`pauseEnd = null`).
  - Fix the stale `:8080` error copy to generic network/server wording.

- [ ] **Step 4: Run Flutter analyze & full test suite**

Run: `cd app && flutter analyze && flutter test -j 1`
Expected: 0 analyzer issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/medications_doses/ app/lib/features/caregiver_dashboard/ app/test/features/caregiver_dashboard/
git commit -m "feat(app): add full caregiver/senior medication description & appointment CRUD forms"
```

---

### Task 5: Upgrade Senior Medication Details, Live Voice Lookup & Empty States

**Files:**
- Modify: `app/lib/features/medications_doses/senior_medications_list_screen.dart`
- Modify: `app/lib/features/medications_doses/next_medication_slot.dart`
- Modify: `app/lib/features/voice_assistant/senior_voice_sheet.dart`
- Test: `app/test/features/medications_doses/medications_and_ramadan_test.dart`
- Test: `app/test/features/voice_assistant/voice_mood_and_pin_reset_test.dart`

**Interfaces:**
- Consumes: `MedicationFormScreen` & `AppointmentFormScreen` from Task 4, `ScheduleRepository` from Task 3.
- Produces:
  - Tapping any medication card in `SeniorMedicationsListScreen` opens a large-text, high-contrast **Medication Detail Sheet** displaying the visual `MedicationFormIcon`, dosage, caregiver's full `optionalNote` instructions, schedule times, start/end dates, and a big `≥ 56dp` **"🔊 Écouter les instructions"** TTS button (plus Edit/Add buttons so autonomous seniors can also manage their own reminders).
  - `NextMedicationSlotCard` shows real loading/empty state (no hardcoded `'Simvastatine'` fallback — Review Focus #4) and picks the chronologically next untaken dose across *all* active medications.
  - `SeniorVoiceSheet` queries the senior's real next medication from `scheduleRepositoryProvider` when answering `nextMedication` intents (falling back to *"Aucun médicament planifié"* when empty).

- [ ] **Step 1: Write failing widget tests**

Add tests verifying:
1. `NextMedicationSlotCard` with an empty schedule renders `"Aucun médicament planifié"` (no `"Simvastatine"` ghost text).
2. Tapping a medication in `SeniorMedicationsListScreen` displays its `optionalNote` instructions and `"Écouter les instructions"` button.
3. `SeniorVoiceSheet` announces the real medication returned by `scheduleRepositoryProvider` (or clean empty message when none).

- [ ] **Step 2: Run tests to verify failure**

Run: `cd app && flutter test test/features/medications_doses/medications_and_ramadan_test.dart test/features/voice_assistant/voice_mood_and_pin_reset_test.dart`
Expected: FAIL on empty-state & live-voice assertions.

- [ ] **Step 3: Implement updates in `senior_medications_list_screen.dart`, `next_medication_slot.dart`, and `senior_voice_sheet.dart`**

- Render each today's dose pill cleanly (`08:00 ✓`, `20:00 [Pris]`) and add the detail sheet + `+ Ajouter` button for seniors.
- Remove hardcoded `'Simvastatine'` strings from `NextMedicationSlotCard` and `SeniorVoiceSheet`.

- [ ] **Step 4: Run Flutter analyze & full test suite**

Run: `cd app && flutter analyze && flutter test -j 1`
Expected: 0 issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/medications_doses/ app/lib/features/voice_assistant/ app/test/
git commit -m "feat(senior): show medication instructions detail sheet, live voice lookup, and honest empty states"
```

---

## Phase C — Real-Phone Native Polish (Calls, WhatsApp, QR Codes, Full AR/Darija & Settings)

### Task 6: Real Native Phone Call / WhatsApp Launch (`url_launcher`) & Scannable QR Code (`qr_flutter`)

**Files:**
- Modify: `app/pubspec.yaml` (add `url_launcher: ^6.3.1` and `qr_flutter: ^4.1.0`)
- Modify: `app/android/app/src/main/AndroidManifest.xml` (add `<queries>` intents for `tel:` and `https://wa.me`)
- Modify: `app/lib/features/assistance_sos/assistance_repository.dart`
- Modify: `app/lib/features/pairing_permissions/pairing_hub_screen.dart`
- Test: `app/test/features/assistance_sos/help_and_sos_screen_test.dart`

**Interfaces:**
- Produces: `Future<void> triggerContactLinkFeedback(BuildContext context, {required String actionLabel, required String uri})` tries `launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication)` and falls back to clipboard + SnackBar when unavailable (Review Focus #5).
- Produces: `PairingHubScreen` displays a crisp `QrImageView` (`200×200`) alongside the 8-char code + one-tap Copy Code button.

- [ ] **Step 1: Add `url_launcher` and `qr_flutter` to `app/pubspec.yaml` and run `flutter pub get`**

- [ ] **Step 2: Write failing test for safe fallback when `url_launcher` throws / returns false in widget tests**

In `help_and_sos_screen_test.dart`, tap `Appeler` and `WhatsApp` and assert no exception is thrown and fallback SnackBar feedback appears in headless tests.

- [ ] **Step 3: Implement `launchUrl` with graceful fallback, Android `<queries>`, and `QrImageView` in `PairingHubScreen`**

- [ ] **Step 4: Run `flutter analyze`, `flutter test -j 1`, and verify Android debug APK builds cleanly**

Run: `cd app && flutter analyze && flutter test -j 1`
Expected: 0 issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add app/pubspec.yaml app/pubspec.lock app/android/app/src/main/AndroidManifest.xml app/lib/features/assistance_sos/assistance_repository.dart app/lib/features/pairing_permissions/pairing_hub_screen.dart app/test/
git commit -m "feat(native): launch native phone dialer and WhatsApp links and render scannable pairing QR codes"
```

---

### Task 7: Complete Profile, Wellbeing Check-in Schedule, CNDP Account Deletion & Full Caregiver AR/Darija Parity

**Files:**
- Modify: `app/lib/features/onboarding_auth/profile_cndp_settings_screen.dart`
- Modify: `app/lib/features/caregiver_dashboard/caregiver_overview_screen.dart`
- Modify: `app/lib/shells/caregiver_shell.dart`
- Test: `app/test/features/onboarding_auth/onboarding_and_pin_a11y_test.dart`
- Test: `app/test/features/caregiver_dashboard/caregiver_masked_overview_test.dart`

**Interfaces:**
- Consumes: `PUT /api/v1/users/me`, `DELETE /api/v1/users/me`, `GET`/`PUT /api/v1/seniors/{id}/wellbeing-settings`.
- Produces:
  - Language switcher (`Français` / `العربية` / `الدارجة`) inside `ProfileCndpSettingsScreen` so caregivers and admins can switch languages too (currently only `SeniorShell` has the toggle!).
  - **Mon profil** editor (full name, phone, relationship label) persisting via `PUT /api/v1/users/me`.
  - **Heure de confirmation quotidienne** card for seniors (deadline time picker + grace minutes via `PUT /api/v1/seniors/{id}/wellbeing-settings`).
  - **Supprimer mon compte (CNDP Loi 09-08)** destructive flow gated by `BinaryConfirmDialog` calling `DELETE /api/v1/users/me` and clearing local session.
  - Full FR / AR / Darija RTL string parity on `CaregiverShell` and `CaregiverOverviewScreen`.

- [ ] **Step 1: Write failing widget tests**

Assert `ProfileCndpSettingsScreen` displays language selector chips, profile edit fields, and CNDP account deletion button gated by `BinaryConfirmDialog`; assert `CaregiverOverviewScreen` renders Arabic RTL headers when locale is `ar_MA`.

- [ ] **Step 2: Run tests to verify failure**

Run: `cd app && flutter test test/features/onboarding_auth/onboarding_and_pin_a11y_test.dart test/features/caregiver_dashboard/caregiver_masked_overview_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement settings controls & Caregiver AR/Darija localization**

- [ ] **Step 4: Run full Flutter analyze, WCAG/RTL suite (`200%` text scale), and backend tests**

Run: `cd app && flutter analyze && flutter test -j 1`
Expected: 0 issues, all tests PASS with zero overflow at 200% font scale.

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/onboarding_auth/profile_cndp_settings_screen.dart app/lib/features/caregiver_dashboard/ app/lib/shells/caregiver_shell.dart app/test/
git commit -m "feat(app): add profile/check-in settings, CNDP account deletion, and caregiver AR/Darija RTL parity"
```

---

## Phase D — Real-Phone Verification, Evidence Logs & Final Release Readiness (`REL-01` → `DOCS-01`)

### Task 8: End-to-End Pixel 7 Verification, Real Hardware Evidence Logs & CI Green Gate

**Files:**
- Update (with REAL observed Pixel 7 test output — never fabricated): `docs/evidence/FE-03-oem-alarms.md`, `docs/evidence/FE-06-real-phone-fcm.md`
- Update: `README.md` (document `--phone=auto|usb|wifi` launcher flags and Caregiver Medication Management flow)

- [ ] **Step 1: Rebuild & deploy to your Pixel 7 via `node scripts/start-aman.mjs --rebuild`**

- [ ] **Step 2: Execute & log real-phone checks on Pixel 7**
  - Caregiver (*Youssef*) adds a new medication with detailed `optionalNote` instructions + 2 times + custom visual icon → verify it appears immediately on *Hajj Ahmed*'s screen, plays via TTS, and schedules exact Android local notification (`adb shell dumpsys alarm | findstr aman_senior`).
  - Caregiver (*Khadija*) sees zero medications (`RG-1`) and cannot edit (`canEditReminders = false`).
  - Senior taps **Appeler** / **WhatsApp** → verify native Pixel 7 dialer / WhatsApp intent opens.
  - Senior triggers 1-tap check-in + 10s Undo, SOS, and Darija voice query → verify live SSE alert arrives on caregiver side.

- [ ] **Step 3: Run full verification across all 3 stacks and confirm GitHub Actions CI is 4/4 GREEN**

Run:
- `node --test scripts/*.test.mjs`
- `cd backend && .\mvnw.cmd verify`
- `cd app && flutter analyze && flutter test -j 1`
- `git push origin main` and verify all 4 GitHub Actions jobs pass (including signed Android AAB).

- [ ] **Step 4: Final external release steps (user-owned accounts)**
  - Supply real Firebase (`FIREBASE_ENABLED=true`, `FCM_PROJECT_ID`, `FCM_OAUTH_TOKEN`) + Meta WhatsApp / Twilio / SMTP keys if demonstrating live external delivery at soutenance.
  - Deploy VPS + TLS (`docker-compose.prod.yml`) and run Google Play 14-day closed test to mark `REL-01` → `DOCS-01` `DONE`.
