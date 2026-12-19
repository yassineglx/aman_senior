package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.assistance.AssistanceRequestedEvent;
import ma.emsi.amansenior.assistance.SosTriggeredEvent;
import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.schedule.DoseMissedEvent;
import ma.emsi.amansenior.schedule.ScheduleModifiedByCaregiverEvent;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.TimeProvider;
import ma.emsi.amansenior.wellbeing.EscalationStepTriggeredEvent;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Sole owner of MISSED_DOSE alert dispatch (RG-1) and RG-5 lock-screen safe push/SMS/WhatsApp/Email payloads.
 */
@Component
class DomainAlertNotificationListener {

    private final NotificationRepository notificationRepository;
    private final OutboundFallbackRepository fallbackRepository;
    private final IdentityFacade identityFacade;
    private final SseAndFcmPushHub pushHub;
    private final TimeProvider timeProvider;
    private final String fallbackProvider;

    DomainAlertNotificationListener(
            NotificationRepository notificationRepository,
            OutboundFallbackRepository fallbackRepository,
            IdentityFacade identityFacade,
            SseAndFcmPushHub pushHub,
            TimeProvider timeProvider,
            @Value("${app.notifications.fallback-provider:mock}") String fallbackProvider
    ) {
        this.notificationRepository = notificationRepository;
        this.fallbackRepository = fallbackRepository;
        this.identityFacade = identityFacade;
        this.pushHub = pushHub;
        this.timeProvider = timeProvider;
        this.fallbackProvider = fallbackProvider;
    }

    @EventListener
    void onDoseMissed(DoseMissedEvent event) {
        // Sole MISSED_DOSE owner: ONLY recipients with RECEIVES_MISSED_DOSE_ALERTS (requires CAN_VIEW_MEDICATIONS)!
        List<UUID> recipients = identityFacade.getRankedAlertRecipientIds(
                event.seniorId(), CarePermission.RECEIVES_MISSED_DOSE_ALERTS
        );
        for (UUID recipientId : recipients) {
            createAndPush(
                    recipientId,
                    event.seniorId(),
                    "MISSED_DOSE",
                    event.doseEventId(),
                    "Rappel non confirmé",
                    "Une prise programmée n'a pas été confirmée. Ouvrez l'application pour voir le détail.",
                    false
            );
        }
    }

    @EventListener
    void onAbsenceEscalation(EscalationStepTriggeredEvent event) {
        boolean triggerFallback = event.escalationLevel() >= 2;
        for (UUID recipientId : event.recipientUserIds()) {
            createAndPush(
                    recipientId,
                    event.seniorId(),
                    "ABSENCE_ALERT",
                    event.alertCaseId(),
                    "Confirmation quotidienne manquante",
                    "Aucune confirmation « Je vais bien » reçue (niveau " + event.escalationLevel() + ").",
                    triggerFallback
            );
        }
    }

    @EventListener
    void onAssistanceRequested(AssistanceRequestedEvent event) {
        for (UUID recipientId : event.recipientUserIds()) {
            createAndPush(
                    recipientId,
                    event.seniorId(),
                    "HELP_REQUEST",
                    event.requestId(),
                    "Demande d'aide",
                    "Votre proche a envoyé une demande d'assistance (" + event.category() + ").",
                    false
            );
        }
    }

    @EventListener
    void onSosTriggered(SosTriggeredEvent event) {
        for (UUID recipientId : event.recipientUserIds()) {
            createAndPush(
                    recipientId,
                    event.seniorId(),
                    "SOS_URGENT",
                    event.requestId(),
                    "SOS Urgent",
                    "Votre proche a déclenché le bouton SOS. Appelez immédiatement (services d'urgence non contactés).",
                    true
            );
        }
    }

    @EventListener
    void onScheduleModifiedByCaregiver(ScheduleModifiedByCaregiverEvent event) {
        createAndPush(
                event.seniorId(),
                event.seniorId(),
                "SCHEDULE_EDITED",
                event.entityId(),
                "Rappel mis à jour",
                "Un proche autorisé a modifié un élément de votre planning.",
                false
        );
    }

    private void createAndPush(
            UUID recipientId,
            UUID seniorId,
            String type,
            UUID refId,
            String safeTitle,
            String safeBody,
            boolean sendCriticalFallbacks
    ) {
        Instant now = timeProvider.now();
        NotificationEntity n = new NotificationEntity();
        n.setId(UUID.randomUUID());
        n.setRecipientUserId(recipientId);
        n.setSeniorId(seniorId);
        n.setType(type);
        n.setReferenceId(refId);
        n.setSafePushTitle(safeTitle);
        n.setSafePushBody(safeBody);
        n.setDeliveryStatus("SENT");
        n.setCreatedAt(now);
        notificationRepository.save(n);

        pushHub.push(recipientId, n);

        if (sendCriticalFallbacks) {
            String status = "mock".equalsIgnoreCase(fallbackProvider) ? "SIMULATED_SENT" : "QUEUED_PROVIDER";
            for (String channel : List.of("WHATSAPP", "SMS", "EMAIL")) {
                fallbackRepository.save(new OutboundFallbackMessageEntity(
                        UUID.randomUUID(), n.getId(), channel, "recipient:" + recipientId,
                        safeTitle + " — " + safeBody, status, now
                ));
            }
        }
    }
}
