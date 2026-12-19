# Aman Senior — Verified Requirements Traceability Matrix (`RF-1.1..6.3` & `RG-1..8`)

## 1. Functional Requirements (`RF-1.1..RF-6.3`)

| Ref | Priority | Phase | Backend Ticket | Frontend Ticket | OpenAPI Endpoint(s) | Verified Automated Test Suite(s) |
|---|---|---|---|---|---|---|
| `RF-1.1` | `M` | Phase 2 | `BE-01`, `BE-02` | `FE-01`, `FE-02` | `/api/v1/auth/{register/*,verify-email,login,refresh,logout,onboard-via-qr}` | `AuthAndCndpIntegrationTest`, `IdentityAccessDeniedTest`, `digit_normalizer_test.dart`, `onboarding_and_pin_a11y_test.dart` |
| `RF-1.2` | `M` | Phase 2 | `BE-01` | `FE-01` | `GET/PUT /api/v1/users/me`, `POST /api/v1/users/me/accept-disclaimer` | `AuthAndCndpIntegrationTest`, `onboarding_and_pin_a11y_test.dart` |
| `RF-1.3` | `M` | Phase 2 | `BE-02` | `FE-02` | `/api/v1/invitations*`, `/api/v1/links/{id}/confirm` | `PairingAndPermissionsIntegrationTest`, `ZeroLeakEndToEndSuiteTest` |
| `RF-1.4` | `M` | Phase 2 | `BE-02` | `FE-02` | `PUT /api/v1/links/{id}/permissions` (7 flags + rank), `DELETE /api/v1/links/{id}` | `PairingAccessDeniedTest`, `permissions_screen_test.dart` |
| `RF-1.5` | `S` | Phase 3 | `BE-07` | `FE-07`, `FE-08` | `/api/v1/auth/pin-reset/{request,pending,{id}/approve}` | `ConflictAndPauseAndPinResetTest`, `ExtensionsAccessDeniedTest` |
| `RF-1.6` | `M` | Phase 2/3 | `BE-01`, `BE-08` | `FE-01` | `GET /api/v1/users/me/export`, `DELETE /api/v1/users/me` + `DataRetentionCleanupJob` (365d) | `AuthAndCndpIntegrationTest`, `ZeroLeakEndToEndSuiteTest` |
| `RF-2.1` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET/POST /api/v1/seniors/{id}/medications`, `PUT/DELETE /api/v1/medications/{id}` | `ScheduleAndRamadanDoseTest`, `ScheduleAccessDeniedTest`, `medications_and_ramadan_test.dart` |
| `RF-2.2` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET/POST /api/v1/seniors/{id}/appointments`, `PUT/DELETE /api/v1/appointments/{id}` | `ScheduleAndRamadanDoseTest`, `ScheduleAccessDeniedTest` |
| `RF-2.3` | `M` | Phase 2 | — | `FE-03` | Local OS notifications (`<= 64` rolling window, `Africa/Casablanca`) | `rolling_64_cap_calculator_test.dart`, `medications_and_ramadan_test.dart` (+ `docs/evidence/FE-03-oem-alarms.md` pending OEM device) |
| `RF-2.4` | `M` | Phase 2 | `BE-03`, `BE-06` | `FE-03` | `POST /api/v1/doses/{taken,snooze}` | `ScheduleAndRamadanDoseTest`, `offline_to_online_journey_test.dart` |
| `RF-2.5` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET /api/v1/seniors/{id}/doses`, `GET /api/v1/seniors/{id}/sync` | `ScheduleAndRamadanDoseTest` |
| `RF-2.6` | `S` | Phase 3 | `BE-07` | `FE-08` | `GET /api/v1/medications/{id}/revisions`, `GET /api/v1/appointments/{id}/revisions` | `ConflictAndPauseAndPinResetTest`, `ExtensionsAccessDeniedTest` |
| `RF-2.7` | `C` | Phase 3 | `BE-03`, `BE-08` | `FE-03`, `FE-07` | `ringtoneKey` & `snoozeMinutes` on `MedicationDto` | `ScheduleAndRamadanDoseTest` |
| `RF-3.1` | `M` | Phase 2 | `BE-04` | `FE-04` | `POST /api/v1/seniors/{id}/checkins`, `DELETE .../checkins/today` (10s UI / 60s API undo) | `WellbeingEscalationIntegrationTest`, `one_tap_checkin_undo_test.dart`, `offline_to_online_journey_test.dart` |
| `RF-3.2` | `M` | Phase 2 | `BE-04` | `FE-04` | `GET /api/v1/seniors/{id}/checkins` | `WellbeingEscalationIntegrationTest`, `WellbeingAccessDeniedTest` |
| `RF-3.3` | `M` | Phase 2 | `BE-04`, `BE-06` | `FE-06` | `POST /api/v1/alerts/{id}/{acknowledge,resolve}` | `WellbeingEscalationIntegrationTest`, `RamadanClockTransitionTest`, `caregiver_masked_overview_test.dart` |
| `RF-3.4` | `S` | Phase 3 | `BE-04`, `BE-07` | `FE-08` | `GET/PUT /api/v1/seniors/{id}/wellbeing-settings` (`pauseStart`, `pauseEnd`) | `WellbeingEscalationIntegrationTest`, `ConflictAndPauseAndPinResetTest` |
| `RF-3.5` | `C` | Phase 3 | `BE-04`, `BE-08` | `FE-07` | `mood` (`GOOD`, `NEUTRAL`, `TIRED`) on `POST /api/v1/seniors/{id}/checkins` | `AdminBlindnessAndStatsTest`, `one_tap_checkin_undo_test.dart` |
| `RF-4.1` | `M` | Phase 2 | `BE-05` | `FE-05` | `GET /api/v1/seniors/{id}/contacts` (`tel:` + `https://wa.me/...`) | `AssistanceAndSosIntegrationTest`, `help_and_sos_screen_test.dart` |
| `RF-4.2` | `M` | Phase 2 | `BE-05` | `FE-05` | `POST /api/v1/assistance-requests` (`CALL_ME`, `VISIT_ME`, `GROCERIES`, `OTHER`) | `AssistanceAndSosIntegrationTest`, `help_and_sos_screen_test.dart` |
| `RF-4.3` | `M` | Phase 2 | `BE-05`, `BE-06` | `FE-05`, `FE-06` | `POST /api/v1/sos` + WhatsApp/SMS/Email fallbacks + Section 3.4 disclaimer | `AssistanceAndSosIntegrationTest`, `CaregiverMaskingAndSafetyAlertTest`, `help_and_sos_screen_test.dart` (+ `docs/evidence/FE-06-real-phone-fcm.md` pending FCM phone) |
| `RF-4.4` | `M` | Phase 2 | `BE-05` | `FE-05`, `FE-06` | `PUT /api/v1/assistance-requests/{id}/status` (`ENVOYEE -> VUE -> ACCEPTEE -> TERMINEE | ANNULEE`) | `AssistanceAndSosIntegrationTest`, `AssistanceAccessDeniedTest` |
| `RF-4.5` | `C` | Phase 3 | — | `FE-07` | Zero-key offline `VoiceAndA11yEngine` (`fr`, `ar`, `ar_MA`) | `voice_mood_and_pin_reset_test.dart` |
| `RF-5.1..5.4` | `M` | Phase 2 | `BE-06` | `FE-06` | `GET /api/v1/caregiver/seniors/{id}/overview`, `/api/v1/notifications*`, `/api/v1/devices` | `CaregiverMaskingAndSafetyAlertTest`, `PlatformAccessDeniedTest`, `ZeroLeakEndToEndSuiteTest`, `caregiver_masked_overview_test.dart` |
| `RF-5.5` | `S` | Phase 3 | `BE-06` | `FE-06`, `FE-08` | `GET /api/v1/caregiver/seniors` | `CaregiverMaskingAndSafetyAlertTest`, `caregiver_masked_overview_test.dart` |
| `RF-5.6` | `C` | Phase 3 | `BE-08` | `FE-08` | `GET /api/v1/seniors/{id}/stats?days=7|30` | `AdminBlindnessAndStatsTest`, `reports_and_admin_ui_test.dart` |
| `RF-6.1` | `S` | Phase 3 | `BE-08` | `FE-08` | `/api/v1/admin/{system-health,users,users/{id}/status}` | `AdminBlindnessAndStatsTest`, `AdminAccessDeniedTest`, `ZeroLeakEndToEndSuiteTest`, `reports_and_admin_ui_test.dart` |
| `RF-6.2` | `M` | Phase 2/3 | `BE-02`, `BE-08` | `FE-08` | `GET /api/v1/admin/audit-logs` | `PairingAndPermissionsIntegrationTest`, `AdminBlindnessAndStatsTest` |
| `RF-6.3` | `S` | Phase 2/3 | `BE-06`, `BE-08` | `FE-08` | `NotificationRetryJob` (`+30s`, `+2m`, `+10m`) + WhatsApp/SMS/Email fallbacks | `CaregiverMaskingAndSafetyAlertTest`, `AdminBlindnessAndStatsTest` |

---

## 2. Management & Security Rules (`RG-1..RG-8` + Cross-Cutting Invariants)

| Rule | Guarantee | Enforcement Point | Verified Test Suite(s) |
|---|---|---|---|
| `RG-1` | Zero access without `ACTIF` link + matching permission; `receives_missed_dose_alerts` requires `can_view_medications` | `chk_missed_dose_requires_med_view` (`V202`), `DefaultIdentityFacade`, `DomainAlertNotificationListener` | `PairingAndPermissionsIntegrationTest`, `CaregiverMaskingAndSafetyAlertTest`, `ZeroLeakEndToEndSuiteTest`, `permissions_screen_test.dart` |
| `RG-2` | Max 5 `ACTIF` caregivers per senior; 8-char invite single-use & 24h expiry (`410 Gone`) | `PairingService` | `PairingAndPermissionsIntegrationTest`, `ZeroLeakEndToEndSuiteTest` |
| `RG-3` | `DoseEvent` transitions to `MANQUEE` once and only once after grace period | `ScheduleService.runMissedDoseEvaluationTick` | `ScheduleAndRamadanDoseTest` |
| `RG-4` | Max 1 daily `ABSENCE` escalation chain; `"Je l'appelle"` halts escalation immediately | `uq_daily_absence_alert` (`V401`), `WellbeingService` | `WellbeingEscalationIntegrationTest` |
| `RG-5` | Zero medication names or clinical motifs in push, WhatsApp, SMS, or Email payloads | `DomainAlertNotificationListener`, `SensitiveStringConverter`, `EncryptionKeyValidator` | `SensitiveStringConverterTest`, `EncryptionKeyValidatorTest`, `CaregiverMaskingAndSafetyAlertTest`, `ZeroLeakEndToEndSuiteTest` |
| `RG-6` | Link revocation terminates access (`403`) and skips mid-escalation immediately | `PairingService.revokeLink`, `WellbeingService` | `ScheduleAccessDeniedTest`, `WellbeingEscalationIntegrationTest`, `ZeroLeakEndToEndSuiteTest` |
| `RG-7` | UTC storage (`TIMESTAMPTZ`) + `Africa/Casablanca` Ramadan `UTC+1 <-> UTC+0` wall-clock safety | `LocalScheduleClock`, `CasablancaScheduleCalculator` | `RamadanClockTransitionTest`, `ScheduleAndRamadanDoseTest`, `medications_and_ramadan_test.dart` |
| `RG-8` | Exclusively synthetic Moroccan family data (`Hajj Ahmed`, `Lalla Fatima`, `Youssef`, `Khadija`, `Admin`) | `MoroccanSyntheticDataSeeder`, `scripts/mock-api-server.mjs` | `mock-api-server.test.mjs`, `aman-senior.postman_collection.json` |
| `WCAG 2.2` | `>= 4.5:1` AA (`>= 7.0:1` AAA High-Contrast), `>= 48dp/64dp` targets, `200%` text scale, `fr` LTR + `ar`/`ar_MA` RTL | `AmanTheme`, `SeniorScaffold`, responsive 200% wrapping | `theme_contrast_test.dart`, `full_app_a11y_and_rtl_suite_test.dart` |
