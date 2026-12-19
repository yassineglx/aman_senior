# REL-01 Evidence Log — Production TLS, Backups, Signed AAB & 14-Day Google Play Closed Test

> **Status:** `IN_PROGRESS — RELEASE ARTIFACTS READY, AWAITING PROD HOST / KEYSTORE / PLAY CONSOLE LAUNCH`
> Do NOT mark `REL-01` `DONE` until the 4 live external gates below are completed and verified.

## Verified Automatically in GitHub Actions CI (`Run 50544704352`)
- [x] `docker-compose.prod.yml` refuses startup when `APP_FIELD_ENCRYPTION_KEY` matches the dev default (`EncryptionKeyValidator` fail-fast verified in CI job `155960169335`)
- [x] `docker-compose.prod.yml` boots cleanly behind **Nginx TLS 1.3** (`https://localhost/actuator/health` -> `UP`) with a 32-byte key
- [x] `scripts/verify-backup-restore.sh` restores the automated `pg-backup` `pg_dump` archive into an isolated PostgreSQL 16 database and verifies schema & rows
- [x] `app/android/app/build.gradle.kts` (`key.properties` / `AMAN_KEYSTORE_*` PKCS12 release signing + core library desugaring) builds and signs `app-release.aab` (`jarsigner -verify -certs` verified in CI job `155960169424`)
- [x] `docs/legal/privacy-policy.html` (bilingual FR/AR CNDP Law 09-08 & Section 3.4 disclaimer)

## Pending Human / External Store Gates
- [ ] Provision public VPS/domain + Let's Encrypt TLS certificate (`fullchain.pem` / `privkey.pem`) and deploy `docker-compose.prod.yml`
- [ ] Host `docs/legal/privacy-policy.html` at a public HTTPS URL for Google Play Data Safety
- [ ] Generate your permanent production upload keystore (`app/android/key.properties`) and build the Play-upload `app-release.aab`
- [ ] Upload signed AAB to **Google Play Console → Closed Testing** with `≥ 12` opted-in testers and track 14 continuous days

| Day | Date | Active Testers (≥ 12) | Crashes / ANRs | Notes |
|---|---|---|---|---|
| Day 1 | _TBD_ | _TBD_ | _TBD_ | _Awaiting Play Console upload_ |
| Day 14 | _TBD_ | _TBD_ | _TBD_ | _Required before production access_ |
