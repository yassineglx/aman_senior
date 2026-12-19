# Aman Senior — User Manual, Operations Guide & 5-Scenario Soutenance Playbook

> **EMSI 5IIR DDSI — Projet de Fin d'Année (PFA)**  
> **Guiding Philosophy:** *« Rassurer vos proches, sans surveillance. » / « طمأنة أقاربك، بدون مراقبة. »*

---

## 1. Strategic Positioning & Moroccan Freemium Model (Report Synthesis)

Existing market apps solve only **one isolated fragment**:
- **Snug** & **OneTap Safe**: radical 1-tap daily check-in (*Snug* is free with a paid **\$12.50/month** human Dispatch tier), but no medication reminders, family help requests, or Arabic/Darija support.
- **KinStatus** & **SafePing**: pioneer dignity-first *"reassurance, not surveillance"* framing, without medication/appointment coordination.
- **AllsOK**: notifies trusted contacts via **WhatsApp or Email**, a channel fit well suited to Moroccan families.

**Aman Senior** unifies **all four pillars** in a single senior-first platform tailored for Morocco (`Africa/Casablanca` Ramadan clock transitions, `fr` LTR + `ar` RTL + `ar_MA` Darija RTL, Arabic-Indic digit normalization `٠..٩ -> 0..9`, offline local alarms & voice intents, **7 granular senior-controlled permissions per relative**, AES-256-GCM clinical encryption, and WhatsApp/SMS/Email safety fallbacks).

---

## 2. Quick Start on Any Computer (Zero-Secret Portability)

### Option A — Full Docker Stack (PostgreSQL 16 + Mailpit + `:8081` Mock + `:8080` API)
```bash
docker compose up -d
cd app && flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```
- API & Swagger UI: http://localhost:8080/swagger-ui.html
- Mailpit Web Inbox (verification & fallback emails): http://localhost:8025
- Contract Mock Server: http://localhost:8081/api/v1/health

### Option B — Zero-Docker Local Mode (Windows `pwsh` / macOS / Linux)
```powershell
# Terminal 1: Spring Boot Backend (H2 PostgreSQL-compatibility mode + Moroccan demo seed)
cd backend
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local,demo"

# Terminal 2: Unified Flutter App (Web / Android / iOS)
cd app
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```
*(If port `8080` is occupied on your laptop, add `"-Dspring-boot.run.arguments=--server.port=8085"` and `--dart-define=API_BASE_URL=http://localhost:8085`.)*

---

## 3. Pre-Seeded Synthetic Moroccan Demo Accounts (`RG-8`)

| Persona | Role | Login Identifier | Secret / PIN | Key Demonstration Purpose |
|---|---|---|---|---|
| **Hajj Ahmed Bennani** | `SENIOR` (`ar_MA`) | `+212600000001` | `1234` (or `١٢٣٤`) | Primary senior: 2 daily medications (`Simvastatine`, `Amlodipine`), 1-tap check-in + 10s Undo, contacts & SOS |
| **Lalla Fatima Alaoui** | `SENIOR` (`fr`) | `+212600000002` | `5678` | Second senior for Caregiver Multi-Senior switcher (`RF-5.5`) |
| **Youssef Bennani** | `PROCHE` (Rank 1) | `youssef.demo@amansenior.ma` | `DemoPass123!` | Full permissions (`canViewMedications = true`, `98%` adherence ring, missed-dose & absence alerts) |
| **Khadija Bennani** | `PROCHE` (Rank 2) | `khadija.demo@amansenior.ma` | `DemoPass123!` | Partial permissions (`canViewCheckins = true`, **`canViewMedications = false`**) — proves `RF-5.4` zero-leak masking |
| **Admin Technique** | `ADMIN` | `admin.demo@amansenior.ma` | `AdminPass123!` | Privacy-blind technical supervision, masked identifiers (`y***@amansenior.ma`), `+35m` demo clock simulator |

---

## 4. Five-Scenario Live Jury Soutenance Playbook (`Section 15.2`)

### Scenario 1 — Offline Medication Reminder, 1-Tap Check-in & 10s Accidental-Tap Undo
1. Log in as **Hajj Ahmed** (`+212600000001` / `١٢٣٤` — highlight Arabic-Indic digit normalization).
2. On Senior Home, tap **`🔊 Écouter`** on the *Simvastatine* card, then tap **`✓ Pris`**.
3. Tap the emerald **`Je vais bien`** hero card once: confirm **zero blocking modal** appears AND the **`Annuler (10s)`** pill counts down. Tap **`Annuler`** within 10s to show accidental-tap safety, then tap **`Je vais bien`** again and pick mood **`😊 Bien`**.
4. *(On phone / Chrome DevTools Offline)* Toggle **Offline**, confirm actions queue immediately with `• hors-ligne`, then toggle **Online** to sync FIFO.

### Scenario 2 — Time-Travel Absence Escalation (`+35m` → Rank 1 → `+20m` → Rank 2) & `"Je l'appelle"`
1. Open a second window logged in as **Admin** (`admin.demo@amansenior.ma`) or call `POST /api/v1/dev/clock/advance {"minutes": 35}` past the `11:00` Casablanca deadline.
2. Switch to **Youssef** (Rank 1): show the Level-1 Absence Alert in **Alertes**.
3. Advance another `+20m`: show Level-2 escalation reaching **Khadija** (Rank 2) + critical WhatsApp/SMS/Email fallback rows (`RG-5` masked).
4. Tap **`Je l'appelle`** as Khadija → escalation halts immediately (`ACKNOWLEDGED`, `RG-4`). Reset clock afterward (`Reset horloge`).

### Scenario 3 — Structured Help Request (`Courses`) & Urgent SOS Lifecycle
1. As **Hajj Ahmed**, tap **`Aide / SOS`** → tap **`Courses`** (`<= 3 taps` total).
2. Tap **`SOS Urgent`**: point out the mandatory **Section 3.4 Non-Emergency Disclaimer** (*"ne contacte pas SAMU / Police / Protection Civile"*) and 1-tap Rank-1 call/WhatsApp buttons.
3. As **Youssef**, tap **`Je m'en occupe`** (`ACCEPTEE`) → show sibling caregivers and Hajj Ahmed see `"✓ Youssef s'en occupe"` to prevent duplicate trips.

### Scenario 4 — Zero-Leak Granular Consent (`Khadija` vs `Youssef` vs `Admin`)
1. Log in as **Khadija** (`khadija.demo@amansenior.ma`): open **Aperçu** for Hajj Ahmed.
   - Daily check-in is visible, while **Médicaments** displays **`"Non partagé — respect de l'espace personnel"`**.
   - Open DevTools Network tab on `/api/v1/caregiver/seniors/{id}/overview`: prove `upcomingMedications` and `todayDosesSummary` are **completely omitted from the HTTP JSON** (`RF-5.4`).
2. Log in as **Admin**: show masked accounts (`y***@amansenior.ma`), delivery KPIs, and `403 Forbidden` on any `/seniors/**` clinical route.

### Scenario 5 — Trilingual FR / AR / Darija (`RTL`), Offline Voice & `200%` WCAG Accessibility
1. On Senior Home, tap **`FR | ع`** in the top bar → switches live to **Arabic (`عربي`)** and **Moroccan Darija (`دارجة`)** with full **`RTL` layout mirroring**.
2. Tap **`تحدث` (Parler)** → tap or speak **`« شنو هو الدوا الجاي ديالي؟ »`** → zero-cloud offline parser answers immediately.
3. Open **Réglages (`⚙️`)** → switch theme to **High-Contrast (`AAA >= 7:1`)** and drag text size slider to **`200%` (`2.0x`)** → confirm zero clipped text or layout overflow.
