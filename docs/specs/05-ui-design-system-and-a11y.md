# Spec 05 — UI Design System, Accessibility (WCAG 2.2 AA), RTL & Reference Screens

> **MANDATORY RULE FOR `UI-00` AND ALL `FE-*` TICKETS:**  
> Before writing any UI mockup or Flutter UI code, the implementing agent MUST read this document, inspect the two visual style benchmark images in `docs/design/inspiration/` (`01-gentle-adherence-ring-and-pill-icons.png` and `02-soft-rounded-header-card-style.png`), AND inspect the target screen reference PNG(s) in `docs/design/references/` produced in ticket `UI-00`. Improvised layouts, cluttered cards, or unapproved color/typography choices are rejected.

---

## 1. Visual Aesthetic, Simplicity & Senior-First UX Laws (`Sections 7 & 11`)

Aman Senior adopts a **gentle, airy, modern, ultra-simple aesthetic** combining:
- **Soft, rounded, uncluttered visual cards** (`24 dp` rounded corners, generous whitespace, calm colored header cards, floating circular adherence progress rings like the `98%` ring in `docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png`, and friendly visual medication shape icons `TABLET_ROUND`, `PILL_OVAL`, `CAPSULE`, `INHALER`, `DROPS`, `PATCH` badged with a crisp green check `✓` once taken — *note: adopt ONLY the gentle visual cleanliness of the inspiration images, NEVER clinical drug-interaction screens*).
- **Radical 1-Tap Check-in Simplicity (*Snug* & *OneTap Safe* benchmark):** Tapping the giant `"Je vais bien"` / `"أنا بخير"` / `"أنا بيخير"` centerpiece completes the daily check-in in **one single tap** with warm visual + audio + haptic feedback and zero blocking popups.
- **Dignity-First Privacy Copy (*"Reassurance, not surveillance"* — *KinStatus* & *SafePing* benchmark):** All onboarding, permission toggles, and caregiver masked-section placeholders use warm trust framing:
  - FR: *"Rassurer vos proches, sans surveillance — vous choisissez toujours ce qui est partagé."*
  - AR: *"طمأنينة لعائلتك، بدون مراقبة — أنت من يقرر دائماً ما يتم مشاركته."*
  - Darija (`ar_MA`): *"طمأنينة لعائلتك بلا مراقبة — نتا اللي كتختار ديما شنو تشارك."*

### Core UX Laws:

1. **One Goal Per Screen (`SeniorShell`):** Every senior screen has **one unmistakable primary action** and a **persistent `"Accueil"` (Home) button** pinned in a predictable top/bottom position.
2. **Zero-Scroll Senior Home Screen (`Section 11`):** The senior's home screen fits without vertical scrolling on standard mobile viewports (`360×800 dp`+), displaying:
   - Next scheduled medication card (with `"🔊 Écouter"` TTS button & `"Pris"` action when due)
   - Giant `"Je vais bien"` daily check-in button (with optional 3-mood strip `RF-3.5` once tapped)
   - Quick visual contacts row (`RF-4.1` 1-tap call)
   - `"Demander de l'aide / SOS"` action button + voice mic button (`RF-4.5`)
3. **3-Tap Maximum Rule:** Every core senior flow (confirm dose, snooze dose, confirm daily check-in, call relative, send help request, trigger SOS) completes in **≤ 3 taps**.
4. **Touch Targets (`Section 7`):**
   - Senior primary action buttons: **`≥ 64 dp` height** (`56 dp` strict minimum).
   - All interactive controls across all 3 shells: **`≥ 48 × 48 dp`** hit area with `≥ 12 dp` spacing between adjacent tappable targets.
5. **Icon + Explicit Label Rule:** No icon-only buttons anywhere in `SeniorShell`. Every icon is paired with an explicit localized text label and semantic `Semantics(label: ...)` screen-reader annotation.
6. **Multi-Sensory Feedback & Safe Destructive Modals:**
   - Every confirmation (`"Pris"`, `"Je vais bien"`, `"Demande envoyée"`) triggers **visual state change + gentle chime + `HapticFeedback.mediumImpact()`**.
   - Every destructive or high-consequence action (revoke caregiver, delete medication, cancel appointment, delete account) displays a full-card modal with oversized **`"Oui"`** and **`"Non"`** buttons.

---

## 2. Theme Tokens (Light, Dark & WCAG High-Contrast — `Section 7 & 3.2`)

All three themes guarantee **WCAG 2.2 AA (`≥ 4.5:1`)** normal text contrast, while **High-Contrast Mode** guarantees **WCAG AAA (`≥ 7.0:1`)** for low-vision seniors.

| Token | Light Theme (Default) | Dark Theme (`3.2`) | High-Contrast Theme (`3.2` / `7`) |
|---|---|---|---|
| `surfaceBackground` | `#FAF8F5` (Warm Ivory) | `#121619` (Deep Slate) | `#FFFFFF` (Pure White) |
| `surfaceCard` | `#FFFFFF` | `#1C2227` | `#FFFFFF` (`2dp` `#000000` border) |
| `textPrimary` | `#14212A` (`14.8:1`) | `#F3F6F8` (`15.1:1`) | `#000000` (`21:1`) |
| `textSecondary` | `#415361` (`7.4:1`) | `#B8C5D0` (`9.2:1`) | `#111111` (`18.5:1`) |
| `brandPrimary` (Calm Teal) | `#0F6B63` (`6.1:1` w/ white) | `#38B2A6` (`8.3:1` w/ dark) | `#004D40` (`9.9:1` w/ white) |
| `checkinSuccess` (Emerald) | `#1B7A43` (`5.4:1` w/ white) | `#4ADE80` (`10.4:1` w/ dark) | `#005A2B` (`8.6:1` w/ white) |
| `warningAmber` (Snooze/Grace) | `#B45309` (`5.0:1` w/ white) | `#FBBF24` (`11.8:1` w/ dark) | `#7C2D12` (`9.4:1` w/ white) |
| `urgentSosRed` (SOS/Alert) | `#B91C1C` (`6.5:1` w/ white) | `#F87171` (`8.1:1` w/ dark) | `#880000` (`10.7:1` w/ white) |
| `borderSubtle` | `#D5DCE2` | `#2E3840` | `#000000` (`2dp` solid) |

---

## 3. Typography, Dynamic Font Scaling & Bilingual/Trilingual RTL

- **Font Families:**
  - **Arabic & Moroccan Darija (`ar`, `ar_MA` — RTL):** `Cairo` (clean, open counters, unambiguous diacritics and numerals at large sizes). Always render **Western Arabic-Indic digits (`0123456789`)** used universally in Morocco for clock times, phone numbers, and dosages!
  - **French (`fr` — LTR):** `Plus Jakarta Sans` (high x-height, clear distinction between `1`, `l`, `I`, `0`, `O`).
- **Type Scale (Base `1.0x`, scalable dynamically up to `2.0x` without text clipping or overflow!):**
  - `seniorHeroButton`: `24 sp` Bold (`line-height: 1.3`)
  - `seniorSectionTitle`: `22 sp` Bold
  - `seniorBody` (**minimum allowed body size in `SeniorShell`**): **`18 sp` Medium** (`line-height: 1.45`)
  - `caregiverBody`: `16 sp` Regular (`18 sp` card titles)
- **Layout Adaptation at `200%` Text Scale:**
  - Horizontal 2-column button rows automatically wrap into vertical 1-column stacks via `LayoutBuilder` when `MediaQuery.textScalerOf(context).scale(18) >= 26`, ensuring zero `RenderFlex overflowed` errors in accessibility tests.
- **Complete RTL Mirroring (`ar` and `ar_MA`):**
  - Use `EdgeInsetsDirectional`, `AlignmentDirectional`, and directional back/chevron icons everywhere (`Icons.arrow_back` auto-mirrors in Flutter `Directionality.rtl`).

---

## 4. Shared Design System Component Contracts (`app/lib/design_system/`)

1. `SeniorScaffold`: Enforces persistent top bar (Language/Voice pill + `"Accueil"` button when not on root), high-contrast safe padding, and optional caregiver-edit / offline sync status banner.
2. `SeniorActionCardButton`: Min height `68 dp`, leading `32 dp` semantic icon, bold title + subtitle, built-in haptic + chime feedback, loading guard against double-taps.
3. `MedicationReminderBanner`: Full-width high-visibility card with `"🔊 Écouter"`, oversized `"J'ai pris"` (`checkinSuccess`) and `"Me rappeler dans 10 min"` (`warningAmber`, disabled with explanation once `snoozeCount == 2`).
4. `BinaryConfirmDialog`: Modal requiring explicit `"Oui"` / `"Non"` `60 dp` buttons for destructive/consent actions.
5. `PermissionToggleTile`: Clear plain-language toggle row with live status badge (`Autorisé` / `Masqué`) used on the Senior's Caregiver Permission screen.
6. `NonMedicalDisclaimerCard`: Standardized `Section 3.4` warning banner reused on First-Launch Onboarding, SOS Screen, and Settings.

---

## 5. Incremental `UI-00a / UI-00b / UI-00c` Reference Batches & 24h Review SLA (`docs/design/references/`)

To prevent a single monolithic review gate from blocking frontend work, the 16 high-resolution PNG reference screens are split into **3 targeted batches**:
- **`UI-00a` (Phase 1 — 3 screens):** `01`, `02`, `05` → unblocks `FE-01` and `FE-02` immediately.
- **`UI-00b` (Phase 2 — 8 screens):** `03, 04, 06, 07, 08, 09, 10, 11` → unblocks `FE-03`, `FE-04`, `FE-05`, and `FE-07`.
- **`UI-00c` (Phase 2 — 5 screens):** `12, 13, 14, 15, 16` → unblocks `FE-06` and `FE-08`.

- **Cross-Machine Generation Strategy:** Use **Stitch MCP / Image Generator** or deterministic HTML/CSS + headless Playwright fallback referencing §2–§3 tokens so generation works zero-secret on any machine.
- **Partial Human Sign-Off & 24-Hour Timebox:** Each batch enters `WAITING_HUMAN_REVIEW` independently. Once a human flips `UI-00a` to `DONE`, `FE-01` & `FE-02` start immediately without waiting for `UI-00b`/`c`. **Timebox Rule:** If any `UI-00x` batch remains in `WAITING_HUMAN_REVIEW` for **> 24 hours**, blocked `FE-*` slices may proceed in `PROVISIONAL_UI` mode following §2–§4 tokens and apply minor visual polish once reviewed.
- **Phase 2 vs Phase 3 Annotation:** `docs/design/references/README.md` annotates which widgets belong to Phase 3 (`[S]` / `[C]`) so Phase 2 (`Priority M`) slices omit unbuilt `[S]`/`[C]` controls cleanly:

| Filename in `docs/design/references/` | Target Shell & Slice | Key Elements Shown |
|---|---|---|
| `01-onboarding-consent-disclaimer-fr.png` | Shared (`FE-01`) | Role choice (`Senior` / `Proche`), CNDP consent & `Section 3.4` disclaimer acceptance |
| `02-senior-pin-qr-login-ar.png` | Senior (`FE-01`) | RTL Arabic/Darija oversized 4–6 digit PIN pad + `"Scanner QR proche"` + `"PIN oublié"` |
| `03-senior-home-dashboard-fr.png` | Senior (`FE-03`, `FE-04`) | Zero-scroll home: Next Medication card + TTS icon, giant `"Je vais bien"` button, Contacts strip, Help/SOS & Voice mic |
| `04-senior-home-dashboard-ar-rtl.png` | Senior (`FE-03`, `FE-04`) | Full RTL Arabic/Darija mirror of Senior Home + High-Contrast / 150% font demonstration |
| `05-senior-pairing-permissions-fr.png` | Senior (`FE-02`, `UI-00a`) | Mutual pairing `"Accepter Youssef ?"` modal + 7 permission toggles (all OFF initially, incl. `receives_missed_dose_alerts`) & escalation rank (`1..5`) |
| `06-senior-dose-notification-modal-fr.png` | Senior (`FE-03`) | Full-screen/banner reminder with `"Pris"`, `"Me rappeler dans 10 min (1/2)"`, `"🔊 Écouter"` |
| `07-senior-medications-appointments-fr.png` | Senior (`FE-03`) | Today's medications & upcoming medical appointments + `"Modifié par Youssef"` notice badge |
| `08-senior-checkin-mood-calendar-fr.png` | Senior (`FE-04`) | Post-confirmation `"Je vais bien"` state + optional 3-icon mood picker + monthly calendar |
| `09-senior-contacts-help-request-fr.png` | Senior (`FE-05`) | Photo contact cards (1-tap call) + 4 big assistance request icons (`Appelle-moi`, `Viens`, `Courses`, `Autre`) |
| `10-senior-sos-urgent-fr.png` | Senior (`FE-05`) | Urgent SOS active state, direct Rank-1 call CTA, live `"Youssef s'en occupe"` status, `Section 3.4` notice |
| `11-senior-voice-assistant-sheet-ar.png` | Senior (`FE-06`) | RTL voice listening bottom sheet showing recognized Darija/Arabic command & TTS response |
| `12-caregiver-multi-senior-overview-fr.png` | Caregiver (`FE-07`) | Multi-senior switcher (`Hajj Ahmed` / `Lalla Fatima`), Today synthesis card, masked-section placeholder (`RF-5.4`) |
| `13-caregiver-schedule-editor-conflict-fr.png` | Caregiver (`FE-07`) | Medication/appointment form + Pause Mode toggle + `RF-2.6` conflict revision history drawer |
| `14-caregiver-alerts-notification-center-fr.png` | Caregiver (`FE-07`) | Real-time alerts inbox (Absence Level 1/2, SOS, Help) with `"Je l'appelle"` & `"Je m'en occupe"` CTAs |
| `15-caregiver-stats-adherence-dark-fr.png` | Caregiver (`FE-08`) | Dark-theme 7/30-day medication adherence & check-in regularity charts + weekly summary card |
| `16-admin-console-web-fr.png` | Admin Web (`FE-08`) | Responsive Web/Desktop Admin Console: system health, delivery retry metrics, account block table, privacy-blind audit log (`dev,demo` time-travel drawer visible in dev badge) |
