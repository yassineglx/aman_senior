# Aman Senior — Requirements Traceability Matrix (`RF` & `RG` → Tickets → OpenAPI → Tests)

| Ref | Priority | Phase | Backend Ticket | Frontend Ticket | OpenAPI Endpoint(s) | Verification Suite |
|---|---|---|---|---|---|---|
| `RF-1.1` | `M` | Phase 2 | `BE-01`, `BE-02` | `FE-01`, `FE-02` | `/api/v1/auth/{register/*,login,refresh,logout,onboard-via-qr}` | `AuthAndCndpIntegrationTest`, `IdentityAccessDeniedTest` |
| `RF-1.2` | `M` | Phase 2 | `BE-01` | `FE-01` | `GET/PUT /api/v1/users/me` | `AuthAndCndpIntegrationTest` |
| `RF-1.3` | `M` | Phase 2 | `BE-02` | `FE-02` | `/api/v1/invitations*`, `/api/v1/links/{id}/confirm` | `PairingAndPermissionsIntegrationTest` |
| `RF-1.4` | `M` | Phase 2 | `BE-02` | `FE-02` | `PUT /api/v1/links/{id}/permissions` (7 flags + rank) | `PairingAccessDeniedTest`, `permissions_screen_test.dart` |
| `RF-1.5` | `S` | Phase 3 | `BE-07` | `FE-07`, `FE-08` | `/api/v1/auth/pin-reset/{request,{id}/approve}` | `ConflictAndPauseAndPinResetTest` |
| `RF-1.6` | `M` | Phase 2 | `BE-01`, `BE-08` | `FE-01` | `GET /users/me/export`, `DELETE /users/me` + 365d job | `AuthAndCndpIntegrationTest` |
| `RF-2.1` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET/POST /seniors/{id}/medications`, `PUT/DELETE /medications/{id}` | `ScheduleAndRamadanDoseTest`, `ScheduleAccessDeniedTest` |
| `RF-2.2` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET/POST /seniors/{id}/appointments`, `PUT/DELETE /appointments/{id}` | `ScheduleAndRamadanDoseTest` |
| `RF-2.3` | `M` | Phase 2 | — | `FE-03` | Local OS notifications (`<=64` rolling window) | `rolling_64_and_ramadan_alarm_test.dart`, `FE-03-oem-alarms.md` |
| `RF-2.4` | `M` | Phase 2 | `BE-03`, `BE-06` | `FE-03` | `POST /api/v1/doses/{taken,snooze}` | `ScheduleAndRamadanDoseTest` |
| `RF-2.5` | `M` | Phase 2 | `BE-03` | `FE-03` | `GET /api/v1/seniors/{id}/doses` | `ScheduleAndRamadanDoseTest` |
| `RF-2.6` | `S` | Phase 3 | `BE-07` | `FE-08` | `GET /api/v1/medications/{id}/revisions` | `ConflictAndPauseAndPinResetTest` |
| `RF-2.7` | `C` | Phase 3 | `BE-08` | `FE-07` | `ringtoneKey` & `snoozeMinutes` on `MedicationDto` | `AdminBlindnessAndStatsTest` |
| `RF-3.1` | `M` | Phase 2 | `BE-04` | `FE-04` | `POST /seniors/{id}/checkins`, `DELETE .../checkins/today` (10s undo) | `WellbeingEscalationIntegrationTest`, `one_tap_checkin_undo_test.dart` |
| `RF-3.2` | `M` | Phase 2 | `BE-04` | `FE-04` | `GET /api/v1/seniors/{id}/checkins` | `WellbeingEscalationIntegrationTest` |
| `RF-3.3` | `M` | Phase 2 | `BE-04`, `BE-06` | `FE-06` | `POST /api/v1/alerts/{id}/{acknowledge,resolve}` | `WellbeingEscalationIntegrationTest`, `RamadanClockTransitionTest` |
| `RF-3.4` | `S` | Phase 3 | `BE-07` | `FE-08` | `PUT /api/v1/seniors/{id}/wellbeing-settings` (`pauseEnd`) | `ConflictAndPauseAndPinResetTest` |
| `RF-3.5` | `C` | Phase 3 | `BE-08` | `FE-07` | `mood` field on `POST /seniors/{id}/checkins` | `non_blocking_mood_test.dart` |
| `RF-4.1` | `M` | Phase 2 | `BE-05` | `FE-05` | `GET /api/v1/seniors/{id}/contacts` | `AssistanceAndSosIntegrationTest` |
| `RF-4.2` | `M` | Phase 2 | `BE-05` | `FE-05` | `POST /api/v1/assistance-requests` | `AssistanceAndSosIntegrationTest` |
| `RF-4.3` | `M` | Phase 2 | `BE-05`, `BE-06` | `FE-05`, `FE-06` | `POST /api/v1/sos` | `AssistanceAndSosIntegrationTest`, `FE-06-real-phone-fcm.md` |
| `RF-4.4` | `M` | Phase 2 | `BE-05` | `FE-05`, `FE-06` | `PUT /api/v1/assistance-requests/{id}/status` | `AssistanceAndSosIntegrationTest` |
| `RF-4.5` | `C` | Phase 3 | — | `FE-07` | On-device `VoiceAndA11yEngine` (`flutter_tts` + `speech_to_text`) | `voice_intent_parser_test.dart` |
| `RF-5.1..5.4` | `M` | Phase 2 | `BE-06` | `FE-06` | `GET /caregiver/seniors/{id}/overview`, `/notifications*` | `CaregiverMaskingAndSafetyAlertTest`, `ZeroLeakEndToEndSuiteTest` |
| `RF-5.5` | `S` | Phase 3 | `BE-06` | `FE-08` | `GET /api/v1/caregiver/seniors` | `admin_and_adherence_ring_test.dart` |
| `RF-5.6` | `C` | Phase 3 | `BE-08` | `FE-08` | `GET /api/v1/seniors/{id}/stats?days=7|30` | `AdminBlindnessAndStatsTest`, `admin_and_adherence_ring_test.dart` |
| `RF-6.1` | `S` | Phase 3 | `BE-08` | `FE-08` | `/api/v1/admin/{system-health,users,users/{id}/status}` | `AdminAccessDeniedTest`, `ZeroLeakEndToEndSuiteTest` |
| `RF-6.2` | `M` | Phase 2/3 | `BE-02`, `BE-08` | `FE-08` | `GET /api/v1/admin/audit-logs` | `PairingAndPermissionsIntegrationTest` |
| `RF-6.3` | `S` | Phase 2/3 | `BE-06`, `BE-08` | `FE-08` | Push retries + Email/WhatsApp/SMS critical fallback | `CaregiverMaskingAndSafetyAlertTest` |
