# Aman Senior — UML Modular Class & Facade Diagram (`DOCS-00` Supervisor Validation)

```mermaid
classDiagram
    class IdentityFacade {
        <<interface>>
        +getSeniorProfile(UUID seniorId) SeniorProfileView
        +assertAccess(UUID actorId, Role role, UUID seniorId, CarePermission perm) void
        +getGrantedPermissions(UUID caregiverId, UUID seniorId) Set~CarePermission~
        +getActiveRecipientsForAlert(UUID seniorId, CarePermission requiredPerm) List~EscalationRecipientDto~
    }

    class CareLinkEntity {
        -UUID id
        -UUID seniorId
        -UUID caregiverId
        -LinkStatus status
        -boolean canViewCheckins
        -boolean canViewMedications
        -boolean canViewAppointments
        -boolean canEditReminders
        -boolean receivesAbsenceAlerts
        -boolean receivesMissedDoseAlerts
        -boolean receivesHelpRequests
        -int escalationRank
    }

    class ScheduleFacade {
        <<interface>>
        +getTodaySummaryForCaregiver(UUID seniorId, Set~CarePermission~ perms) SeniorTodayScheduleSummary
        +getAdherenceStats(UUID seniorId, int days) AdherenceStatsDto
        +exportSeniorScheduleData(UUID seniorId) Map
    }

    class MedicationEntity {
        -UUID id
        -UUID seniorId
        -String nameEnc
        -String dosageNoteEnc
        -FormIconKey formIconKey
        -FrequencyType frequencyType
        -List~String~ timesOfDay
        -long version
    }

    class WellbeingFacade {
        <<interface>>
        +getTodayStatus(UUID seniorId) TodayCheckinStatusDto
        +getRegularityStats(UUID seniorId, int days) CheckinRegularityStatsDto
        +runEscalationEvaluationTick() void
    }

    class AssistanceFacade {
        <<interface>>
        +getActiveRequestsForSenior(UUID seniorId) List~OpenAssistanceSummaryDto~
    }

    class PlatformFacade {
        <<interface>>
        +dispatchNotification(NotificationCommand cmd) void
        +recordAudit(AuditEntryCommand cmd) void
    }

    IdentityFacade ..> CareLinkEntity : encapsulates (.internal)
    ScheduleFacade ..> MedicationEntity : encapsulates (.internal)
    ScheduleFacade --> IdentityFacade : verifies permissions
    WellbeingFacade --> IdentityFacade : fetches ranked recipients
    AssistanceFacade --> IdentityFacade : fetches help recipients
    PlatformFacade --> IdentityFacade : enforces receivesMissedDoseAlerts
```
