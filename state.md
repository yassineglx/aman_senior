# Aman Senior — Live Multi-Agent State Snapshot (`state.md`)

> **AUTO-COMPUTED VIEW — DO NOT HAND-EDIT `READY` OR `BLOCKED` IN THIS FILE!**
> Authoritative ticket state lives in isolated per-ticket files under [`state/tickets/<ID>.json`](./state/tickets/) to guarantee **zero Git merge conflicts** across parallel branches.
> Always run **`node scripts/state.mjs status`** for live computed `READY` / `STALE (>48h)` / `PROVISIONAL_UI (>24h)` state, and see [`state/blockers.md`](./state/blockers.md) for any cross-stack contract issues.

- **Currently Claimable (`READY`):** _None_

| ID | Phase | Stack | Vertical Slice Title | Computed Status | Blocked By | Owner | Branch |
|---|---|---|---|---|---|---|---|
| `DOCS-00` | Phase 1 | Docs/API | Supervisor UML, MCD/MLD, OpenAPI 3.1 Contract & :8081 Mock Server | `DONE` | — | phase1-bootstrap | `ticket/docs-00` |
| `INFRA-00` | Phase 1 | Infra | Conflict-Free State CLI, Zero-Secret Docker Stack & CI Gate | `DONE` | — | phase1-bootstrap | `ticket/infra-00` |
| `BE-00` | Phase 1 | Backend | Spring Boot 3.4 Modulith, ArchUnit, Prod Crypto Guard & Ramadan Clock | `DONE` | `INFRA-00` | phase1-bootstrap | `ticket/be-00` |
| `FE-00` | Phase 1 | Frontend | Unified Flutter App, Theme Tokens, 4 Deep Engines & Slot Shells | `DONE` | — | phase1-bootstrap | `ticket/fe-00` |
| `UI-00a` | Phase 1 | Design | Batch A Reference PNGs (01, 02, 05) — Unblocks FE-01 & FE-02 (24h SLA) | `DONE` | — | phase1-bootstrap | `ticket/ui-00a` |
| `UI-00b` | Phase 2 | Design | Batch B Senior Core Reference PNGs (03, 04, 06..11) (24h SLA) | `DONE` | `UI-00a` | antigravity | `ticket/ui-00b` |
| `UI-00c` | Phase 2 | Design | Batch C Caregiver & Admin Reference PNGs (12..16) (24h SLA) | `DONE` | `UI-00a` | antigravity | `ticket/ui-00c` |
| `BE-01` | Phase 2 | Backend | Identity, Auth, Lockout, Disclaimer, CNDP & IdentityAccessDeniedTest | `DONE` | `BE-00`, `DOCS-00` | antigravity | `ticket/be-01` |
| `BE-02` | Phase 2 | Backend | Bidirectional Pairing, 7-Toggle+Rank Permissions, Audit & PairingAccessDeniedTest | `DONE` | `BE-01` | antigravity | `ticket/be-02` |
| `BE-03` | Phase 2 | Backend | Encrypted Meds (V301), Ramadan Dose State Machine, Appointments & ScheduleAccessDeniedTest | `DONE` | `BE-02` | antigravity | `ticket/be-03` |
| `BE-04` | Phase 2 | Backend | 1-Tap Check-in + 60s Undo (V401), Ramadan Absence Escalation & WellbeingAccessDeniedTest | `DONE` | `BE-02` | antigravity | `ticket/be-04` |
| `BE-05` | Phase 2 | Backend | Visual Contacts, Help Lifecycle, Urgent SOS (V501) & AssistanceAccessDeniedTest | `DONE` | `BE-02` | antigravity | `ticket/be-05` |
| `BE-06` | Phase 2 | Backend | Real FCM + SSE + WhatsApp/SMS/Email Alerts, Sole MISSED_DOSE Owner & Masked Overview | `DONE` | `BE-03`, `BE-04`, `BE-05` | antigravity | `ticket/be-06` |
| `FE-01` | Phase 2 | Frontend | Onboarding, Consent/Disclaimer, Senior PIN Auth & CNDP Settings UI | `DONE` | `FE-00`, `DOCS-00`, `UI-00a` | antigravity | `ticket/fe-01` |
| `FE-02` | Phase 2 | Frontend | Bidirectional Pairing, 4-Step QR Onboard & 7-Toggle Permissions UI | `DONE` | `FE-01`, `DOCS-00`, `UI-00a` | antigravity | `ticket/fe-02` |
| `FE-03` | Phase 2 | Frontend | Offline Meds Slot, Ramadan 64-Slot Local Alarms, Pill Icons & OEM Device Log | `DONE` | `FE-01`, `DOCS-00`, `UI-00b` | antigravity | `ticket/fe-03` |
| `FE-04` | Phase 2 | Frontend | Snug-Style 1-Tap Check-in Slot + 10s Non-Blocking Undo & Calendar UI | `DONE` | `FE-01`, `DOCS-00`, `UI-00b` | antigravity-agent | `ticket/fe-04` |
| `FE-05` | Phase 2 | Frontend | Quick Contacts (tel:/wa.me) & Help/SOS Slots UI | `DONE` | `FE-01`, `DOCS-00`, `UI-00b` | antigravity-agent | `ticket/fe-05` |
| `FE-06` | Phase 2 | Frontend | Caregiver Masked Dashboard, Live FCM+SSE Alerts & Real-Phone Closed-App Log (MVP GATE) | `DONE` | `FE-02`, `FE-03`, `FE-04`, `FE-05`, `BE-06`, `UI-00c` | antigravity-agent | `ticket/fe-06` |
| `REL-01` | Phase 3 | Release | Prod TLS + Daily Backups, CNDP Privacy Policy, Signed AAB & 14-Day Play Closed Test | `IN_PROGRESS` | `BE-06`, `FE-06` | antigravity-agent | `ticket/rel-01` |
| `BE-07` | Phase 3 | Backend | Caregiver PIN Reset, Pause Mode & LWW Conflict Revisions (+5m Skew Clamp) | `DONE` | `BE-06` | antigravity-agent | `ticket/be-07` |
| `BE-08` | Phase 3 | Backend | 7/30d Stats, Mood, Retries, 365-Day Retention Purge & Privacy-Blind Admin API | `DONE` | `BE-06` | antigravity-agent | `ticket/be-08` |
| `FE-07` | Phase 3 | Frontend | Offline FR/AR/Darija Voice Assistant, Non-Blocking Mood, Themes & PIN Reset UI | `DONE` | `FE-06`, `BE-07`, `BE-08`, `UI-00b` | antigravity-agent | `ticket/fe-07` |
| `FE-08` | Phase 3 | Frontend | Multi-Senior, Pause, Conflict Drawer, 98%-Ring Reports & Web/Mobile Admin UI | `DONE` | `FE-06`, `BE-07`, `BE-08`, `UI-00c` | antigravity-agent | `ticket/fe-08` |
| `QA-01` | Phase 4 | QA / BE | Aggregated Cross-Module Zero-Leak Suite, Newman CI & Dockerized k6 (p95 < 500ms) | `DONE` | `BE-07`, `BE-08` | antigravity-agent | `ticket/qa-01` |
| `QA-02` | Phase 4 | QA / FE | Full-App WCAG 2.2 AA (200% Scale, Tap Targets, Contrast), RTL & Offline Sync Suite | `DONE` | `FE-07`, `FE-08` | antigravity-agent | `ticket/qa-02` |
| `DOCS-01` | Phase 4 | Docs | Final EMSI PFA Test Report, Verified Traceability Matrix, Manual & Soutenance Playbook | `BLOCKED` | `DOCS-00`, `REL-01`, `QA-01`, `QA-02` | — | — |

---

See [`state/log.md`](./state/log.md) for append-only session history and [`AGENTS.md`](./AGENTS.md) for the atomic claim-and-push protocol.
