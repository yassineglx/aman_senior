# Aman Senior — UML State Machine Diagrams (`DOCS-00` Supervisor Validation)

## 1. `DoseEvent` State Machine (`RF-2.4, RG-3`)

```mermaid
stateDiagram-v2
    [*] --> PLANIFIEE
    PLANIFIEE --> NOTIFIEE : Local alarm triggers
    PLANIFIEE --> PRISE : Confirmed early/offline
    NOTIFIEE --> PRISE : Senior taps "Pris"
    NOTIFIEE --> REPORTEE : "Me rappeler dans 10m" (snoozeCount < 2)
    REPORTEE --> NOTIFIEE : Snooze timer elapses
    REPORTEE --> PRISE : Senior taps "Pris"
    PLANIFIEE --> MANQUEE : Grace (+60m) elapsed [once only, RG-3]
    NOTIFIEE --> MANQUEE : Grace (+60m) elapsed [once only, RG-3]
    REPORTEE --> MANQUEE : Grace (+60m) elapsed [once only, RG-3]
    PRISE --> [*]
    MANQUEE --> [*]
```

## 2. `AlertCase` Absence Escalation State Machine (`RF-3.3, RG-4`)

```mermaid
stateDiagram-v2
    [*] --> OPEN : Deadline + 30m grace (Level 1 -> Rank 1)
    OPEN --> OPEN : +20m unacknowledged (Level 2 -> Rank 2, Level 3 -> All)
    OPEN --> ACKNOWLEDGED : Caregiver taps "Je l'appelle" (stops escalation!)
    OPEN --> RESOLVED : Late offline Senior check-in syncs (auto-resolve)
    ACKNOWLEDGED --> RESOLVED : Caregiver taps "Clore l'alerte"
    RESOLVED --> [*]
```

## 3. `AssistanceRequest` & Urgent SOS Lifecycle (`RF-4.4`)

```mermaid
stateDiagram-v2
    [*] --> ENVOYEE : Senior sends Help Request or SOS
    ENVOYEE --> VUE : First caregiver views request
    ENVOYEE --> ACCEPTEE : Caregiver taps "Je m'en occupe"
    VUE --> ACCEPTEE : Caregiver taps "Je m'en occupe"
    ENVOYEE --> ANNULEE : Senior cancels
    VUE --> ANNULEE : Senior cancels
    ACCEPTEE --> TERMINEE : Caregiver/Senior marks completed
    TERMINEE --> [*]
    ANNULEE --> [*]
```
