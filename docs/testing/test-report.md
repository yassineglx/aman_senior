# Aman Senior — Automated, Security & Accessibility Test Report (EMSI 5IIR PFA)

> **Document Status:** Automated local suites verified (`PASS`); physical hardware & Google Play 14-day closed test logs remain explicitly marked `PENDING` until executed on target devices.

---

## 1. Executive Verification Summary

| Suite / Gate | Command | Scope | Measured Result | Status |
|---|---|---|---|---|
| **State DAG & `:8081` OpenAPI Mock** | `node --test scripts/*.test.mjs` | Conflict-free ticket CLI (`48h` stale, `24h` UI SLA) + zero-dep OpenAPI mock server | `6 / 6` tests passed | `VERIFIED` |
| **Spring Modulith Architecture** | `mvnw verify` (`ModulithArchitectureTest`) | 5 deep backend modules (`identity`, `schedule`, `wellbeing`, `assistance`, `platform`), zero `.internal` leaks | `1 / 1` passed | `VERIFIED` |
| **Backend Unit, Integration & Ramadan Clock** | `mvnw verify` | Argon2id, AES-256-GCM, prod crypto fail-fast, 2027 Ramadan `UTC+1 <-> UTC+0`, 10s/60s undo, LWW `+5m` skew clamp, retries & 365d purge | `34 / 34` tests passed (`0` failures) | `VERIFIED` |
| **Shift-Left RBAC & Cross-Module Zero-Leak** | `*AccessDeniedTest` (7 suites) + `ZeroLeakEndToEndSuiteTest` | `401`, `403 ADMIN blindness`, `403 IDOR`, `403 missing permission`, `403 revoked link`, `410` invite reuse/expiry, `RG-5` push masking | `0` leaks across all endpoints | `VERIFIED` |
| **Live OpenAPI 3.1 Path Conformance** | `ZeroLeakEndToEndSuiteTest` (`/v3/api-docs` vs `docs/api/openapi.yaml`) | Verifies all `47` documented `/api/v1/*` paths exist in live Spring Boot MVC | `47 / 47` paths matched | `VERIFIED` |
| **JaCoCo Backend Code Coverage** | `mvnw verify` (`jacoco-maven-plugin` `0.8.12`) | Enforces `>= 70%` instruction coverage gate | **72.26% instructions** (`10,172 / 14,077`), **79.75% lines** (`2,146 / 2,691`) | `VERIFIED` |
| **Flutter Static Analysis** | `flutter analyze` | Strict Dart 3 type/lint analysis across `lib/`, `test/`, `integration_test/` | `No issues found!` | `VERIFIED` |
| **Flutter WCAG 2.2 AA/AAA, `200%` Scale, RTL & Offline Sync** | `flutter test -j 1` | `Light`/`Dark`/`HighContrast` contrast, `androidTapTargetGuideline` (`>=48dp`/`>=64dp`), `1.0x` & `2.0x` scale in `fr`/`ar`/`ar_MA`, Airplane-mode FIFO outbox sync | `19 / 19` tests passed | `VERIFIED` |
| **Flutter Production Web Build** | `flutter build web --no-wasm-dry-run` | Release compilation + Material icon tree-shaking (`99.2%` reduction) | `Built build/web` | `VERIFIED` |
| **Signed Android Release AAB (`REL-01`)** | `flutter build appbundle --release` + `jarsigner -verify -certs` | Gradle `key.properties` / `AMAN_KEYSTORE_*` PKCS12 signing + core library desugaring (`minSdk 24`, `compileSdk 36`) | Signed `app-release.aab` verified in GitHub Actions Run `50544704352` | `VERIFIED (CI)` |
| **Dockerized `k6` 50-VU Load Benchmark (`QA-01`)** | `grafana/k6 run infra/k6/load-test.js` (vs PostgreSQL 16 + Spring Boot) | 50 concurrent VUs hitting `/checkins`, `/doses/taken`, `/overview` (`p(95) < 500ms`, `< 1%` errors) | Thresholds passed in GitHub Actions Run `50544704352` | `VERIFIED (CI)` |
| **Prod Crypto Fail-Fast, Nginx TLS 1.3 & Backup Drill (`REL-01`)** | `docker-compose.prod.yml` + `scripts/verify-backup-restore.sh` | Dev-key startup rejection, `https://localhost/actuator/health` TLS 1.3, daily `pg_dump` & isolated `pg_restore` | All 3 checks passed in GitHub Actions Run `50544704352` | `VERIFIED (CI)` |
| **Live HTTP End-to-End Smoke Test** | PowerShell REST + Headless Newman (`12` assertions) | Arabic-Indic PIN `١٢٣٤`, 1-tap check-in + `204` undo, Khadija medication omission, Youssef full view, `+35m` clock advance, SOS `RG-5` fallbacks, `403` ADMIN block | Passed locally & via Newman in Run `50544704352` | `VERIFIED` |

---

## 2. Pending Physical Device & Google Play Store Gates (Human Action Required)

All software, Docker/TLS infrastructure, load tests, and signed AAB builds are verified in CI (`https://github.com/yassineglx/aman_senior/actions/runs/50544704352`). Only the three external hardware/store steps below require human execution:

| Gate | Artifact / Script | Current State | Action Required to Close |
|---|---|---|---|
| **Android OEM Offline Alarm Survival (`FE-03`)** | `docs/evidence/FE-03-oem-alarms.md` | `PENDING PHYSICAL DEVICE` | Install release build on Xiaomi/Samsung/Huawei/Oppo, enable Airplane Mode, and record `< 30s` local alarm trigger drift. |
| **Closed-App Real FCM Safety Wakeup (`FE-06`)** | `docs/evidence/FE-06-real-phone-fcm.md` | `PENDING PHYSICAL DEVICE` | Set `FIREBASE_ENABLED=true` with a Firebase service account, swipe-close the caregiver app on a real phone, trigger SOS & Level-1 Absence, and record lock-screen arrival. |
| **Public VPS Hosting & 14-Day Google Play Closed Test (`REL-01`)** | `docs/evidence/REL-01-play-closed-test.md` | `IN_PROGRESS` | Host `docs/legal/privacy-policy.html` on public HTTPS, sign `app-release.aab` with your production Play upload keystore, and run 14 continuous days (`>= 12` opted-in testers) on Google Play Console. |
