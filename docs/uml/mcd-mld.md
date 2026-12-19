# Aman Senior — Conceptual & Logical Data Model (`MCD / MLD` — `DOCS-00`)

```mermaid
erDiagram
    USERS ||--o{ CARE_LINKS : "senior_id / caregiver_id (max 5 ACTIF)"
    USERS ||--o{ INVITATIONS : "creates / claims"
    USERS ||--o{ MEDICATIONS : "owns"
    MEDICATIONS ||--o{ DOSE_EVENTS : "UNIQUE(medication_id, scheduled_at)"
    USERS ||--o{ APPOINTMENTS : "owns"
    USERS ||--o{ ENTITY_REVISIONS : "LWW conflict history (AES-GCM)"
    USERS ||--|| WELLBEING_SETTINGS : "window, deadline, pause_end"
    USERS ||--o{ DAILY_CHECKINS : "UNIQUE(senior_id, local_date)"
    USERS ||--o{ ALERT_CASES : "UNIQUE(senior_id, local_date) WHERE ABSENCE"
    USERS ||--o{ ASSISTANCE_REQUESTS : "help & SOS"
    USERS ||--o{ NOTIFICATIONS : "RG-5 masked push"
    NOTIFICATIONS ||--o{ OUTBOUND_FALLBACK_MESSAGES : "Email / WhatsApp / SMS"
    USERS ||--o{ AUDIT_LOGS : "append-only privacy-blind"

    CARE_LINKS {
        uuid id PK
        uuid senior_id FK
        uuid caregiver_id FK
        varchar status "EN_ATTENTE | ACTIF | REVOQUE"
        boolean can_view_checkins
        boolean can_view_medications
        boolean can_view_appointments
        boolean can_edit_reminders
        boolean receives_absence_alerts
        boolean receives_missed_dose_alerts "CHECK (NOT receives_missed_dose_alerts OR can_view_medications)"
        boolean receives_help_requests
        smallint escalation_rank "1..5"
    }
```

## Disjoint Flyway Module Ranges (`spring.flyway.out-of-order=true`)
- `V100__*`: Baseline & `shedlock` (`BE-00`)
- `V200__*`: `users`, `refresh_tokens`, `invitations`, `care_links`, `pin_reset_requests` (`BE-01`, `BE-02`, `BE-07`)
- `V300__*`: `medications`, `dose_events`, `appointments`, `entity_revisions` (`BE-03`, `BE-07`)
- `V400__*`: `wellbeing_settings`, `daily_checkins`, `alert_cases` (`BE-04`)
- `V500__*`: `assistance_requests` (`BE-05`)
- `V600__*`: `audit_logs`, `notifications`, `device_tokens`, `outbound_fallback_messages` (`BE-02`, `BE-06`, `BE-08`)
