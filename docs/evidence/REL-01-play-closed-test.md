# REL-01 Evidence Log — Production TLS, Backups, Signed AAB & 14-Day Google Play Closed Test

> **Status:** `IN_PROGRESS — RELEASE ARTIFACTS READY, AWAITING PROD HOST / KEYSTORE / PLAY CONSOLE LAUNCH`
> Do NOT mark `REL-01` `DONE` until the 4 live external gates below are completed and verified.

## Ready in Repository
- [x] `docker-compose.prod.yml` (enforces `SPRING_PROFILES_ACTIVE=prod`, external `APP_FIELD_ENCRYPTION_KEY`, Nginx TLS 1.3, daily `pg_dump` backup container)
- [x] `infra/nginx/nginx.prod.conf` (HTTPS redirect, TLS 1.2/1.3, SSE unbuffered proxy)
- [x] `scripts/verify-backup-restore.sh` (isolated PostgreSQL restore verification script)
- [x] `docs/legal/privacy-policy.html` (bilingual FR/AR CNDP Law 09-08 & Section 3.4 disclaimer)
- [x] `app/android/key.properties.example` (env/file signing template, never committed with secrets)

## Pending Human / External Gates
- [ ] Provision VPS/domain + TLS certificate (`fullchain.pem` / `privkey.pem`) and run `docker compose -f docker-compose.prod.yml up -d`
- [ ] Confirm startup fails when `APP_FIELD_ENCRYPTION_KEY` is blank or dev default, and boots cleanly with a real 32-byte key
- [ ] Run `./scripts/verify-backup-restore.sh` against a live production dump
- [ ] Generate upload keystore, configure `app/android/key.properties`, build signed `flutter build appbundle --release`
- [ ] Host `docs/legal/privacy-policy.html` at a public HTTPS URL
- [ ] Upload signed AAB to **Google Play Console → Closed Testing** with `≥ 12` opted-in testers and track 14 continuous days

| Day | Date | Active Testers (≥ 12) | Crashes / ANRs | Notes |
|---|---|---|---|---|
| Day 1 | _TBD_ | _TBD_ | _TBD_ | _Awaiting Play Console upload_ |
| Day 14 | _TBD_ | _TBD_ | _TBD_ | _Required before production access_ |
