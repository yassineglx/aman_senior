# Aman Senior — UI Reference Screens (`docs/design/references/`)

All Frontend (`FE-*`) agents MUST inspect both [`../inspiration/`](../inspiration/) and the batch PNGs below alongside [`../../specs/05-ui-design-system-and-a11y.md`](../../specs/05-ui-design-system-and-a11y.md) before writing Flutter widget code.

## Batch Status & 24-Hour Review SLA

- **`UI-00a` (Generated — `WAITING_HUMAN_REVIEW`):** Unblocks `FE-01` and `FE-02` upon human approval (`node scripts/state.mjs complete UI-00a "Human approved"`), or after 24h via `PROVISIONAL_UI` mode.
  - `01-onboarding-consent-disclaimer-fr.png` (`FE-01`) — Role selection, *"Rassurer vos proches, sans surveillance"*, CNDP consent & `Section 3.4` non-medical SOS disclaimer.
  - `02-senior-pin-qr-login-ar.png` (`FE-01`, `FE-02`) — RTL Arabic senior PIN keypad (`>=64dp` targets, Western digits `0..9`), Caregiver QR scan (`FE-02`), and `[Phase 3 / S]` `"نسيت الرمز السري؟"` (`FE-07` PIN reset link — omit/hide in `FE-01` until `FE-07`).
  - `05-senior-pairing-permissions-fr.png` (`FE-02`) — Mutual `"Oui / Non"` pairing confirmation, **7 explicit permission toggles** (all `OFF` / `Masqué` initially, including `receives_missed_dose_alerts`) + `escalation_rank (1..5)` selector & instant link revocation.
- **`UI-00b` (`Phase 2`):** Senior screens `03, 04, 06..11` (unblocks `FE-03`, `FE-04`, `FE-05`, `FE-07`).
- **`UI-00c` (`Phase 2`):** Caregiver & Admin screens `12..16` (unblocks `FE-06`, `FE-08`).
