# Aman Senior — UML Sequence Diagrams (`DOCS-00` Supervisor Validation)

## 1. Offline Medication Alarm, Confirmation & Sync (`RF-2.3, RF-2.4, Section 8.3`)

```mermaid
sequenceDiagram
    actor Senior
    participant Alarm as LocalAlarmEngine (OS)
    participant Drift as SyncAndStorageEngine (Drift)
    participant API as Schedule Module (/api/v1)

    Note over Senior,Drift: Airplane Mode (Offline)
    Alarm->>Senior: Fires exact local notification (<30s) ["Pris" / "Reporter 10m"]
    Senior->>Drift: Taps "Pris"
    Drift->>Drift: Transaction: mark DoseEvent PRISE + enqueue outbox_mutations
    Drift->>Alarm: Cancel snooze & replenish rolling <=64 window
    Note over Drift,API: Connectivity Restored
    Drift->>API: POST /api/v1/doses/taken (X-Idempotency-Key, medicationId, scheduledAt)
    API-->>Drift: 200 OK (idempotent upsert)
```

## 2. Daily Check-in Absence Escalation & `"Je l'appelle"` Halt (`RF-3.3, RG-4`)

```mermaid
sequenceDiagram
    participant Job as WellbeingEscalationJob (ShedLock)
    participant Platform as Platform Module (FCM/SSE + WhatsApp/Email)
    actor Rank1 as Proche Rang 1 (Youssef)
    actor Rank2 as Proche Rang 2 (Khadija)

    Note over Job: 11:30 Africa/Casablanca (Deadline 11:00 + 30m grace)
    Job->>Job: Open AlertCase(ABSENCE, level=1) [UNIQUE(senior_id, local_date)]
    Job->>Platform: EscalationStepTriggeredEvent (Level 1)
    Platform->>Rank1: High-priority FCM Push + SSE
    Note over Job: 11:50 (+20m without acknowledgment)
    Job->>Job: Escalate AlertCase to level=2
    Job->>Platform: EscalationStepTriggeredEvent (Level 2)
    Platform->>Rank2: High-priority FCM Push + Email/WhatsApp fallback
    Rank2->>Job: POST /api/v1/alerts/{id}/acknowledge ("Je l'appelle")
    Job->>Job: Status = ACKNOWLEDGED (halts Level 3 escalation immediately!)
    Job->>Platform: Broadcast "Pris en charge par Khadija"
```
