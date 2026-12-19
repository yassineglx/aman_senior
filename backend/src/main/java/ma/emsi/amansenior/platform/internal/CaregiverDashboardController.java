package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.assistance.AssistanceFacade;
import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.identity.SeniorProfileView;
import ma.emsi.amansenior.schedule.ScheduleFacade;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import ma.emsi.amansenior.wellbeing.WellbeingFacade;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/caregiver")
class CaregiverDashboardController {

    private final IdentityFacade identityFacade;
    private final ScheduleFacade scheduleFacade;
    private final WellbeingFacade wellbeingFacade;
    private final AssistanceFacade assistanceFacade;
    private final NotificationRepository notificationRepository;
    private final TimeProvider timeProvider;

    CaregiverDashboardController(
            IdentityFacade identityFacade,
            ScheduleFacade scheduleFacade,
            WellbeingFacade wellbeingFacade,
            AssistanceFacade assistanceFacade,
            NotificationRepository notificationRepository,
            TimeProvider timeProvider
    ) {
        this.identityFacade = identityFacade;
        this.scheduleFacade = scheduleFacade;
        this.wellbeingFacade = wellbeingFacade;
        this.assistanceFacade = assistanceFacade;
        this.notificationRepository = notificationRepository;
        this.timeProvider = timeProvider;
    }

    @GetMapping("/seniors")
    List<Map<String, Object>> listLinkedSeniors(@AuthenticationPrincipal AuthenticatedPrincipal actor) {
        if (actor.role() != Role.PROCHE) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PROCHE_ONLY", "Caregiver role required");
        }
        List<Map<String, Object>> seniors = new ArrayList<>();
        for (UUID seniorId : identityFacade.getActiveSeniorIdsForCaregiver(actor.userId())) {
            SeniorProfileView profile = identityFacade.getSeniorProfile(seniorId);
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("seniorId", profile.id());
            row.put("seniorName", profile.fullName());
            row.put("preferredLocale", profile.preferredLocale());
            row.put("linkStatus", "ACTIF");
            seniors.add(row);
        }
        return seniors;
    }

    @GetMapping("/seniors/{seniorId}/overview")
    Map<String, Object> getMaskedOverview(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_PERSONAL_DATA_BLINDNESS", "Admin denied");
        }
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, null);
        SeniorProfileView senior = identityFacade.getSeniorProfile(seniorId);
        Set<CarePermission> perms = identityFacade.getGrantedPermissions(actor.userId(), seniorId);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("seniorId", senior.id());
        body.put("seniorName", senior.fullName());
        body.put("grantedPermissions", Map.of(
                "canViewCheckins", perms.contains(CarePermission.CAN_VIEW_CHECKINS),
                "canViewMedications", perms.contains(CarePermission.CAN_VIEW_MEDICATIONS),
                "canViewAppointments", perms.contains(CarePermission.CAN_VIEW_APPOINTMENTS),
                "canEditReminders", perms.contains(CarePermission.CAN_EDIT_REMINDERS),
                "receivesAbsenceAlerts", perms.contains(CarePermission.RECEIVES_ABSENCE_ALERTS),
                "receivesMissedDoseAlerts", perms.contains(CarePermission.RECEIVES_MISSED_DOSE_ALERTS),
                "receivesHelpRequests", perms.contains(CarePermission.RECEIVES_HELP_REQUESTS)
        ));

        // Strict server-side omission (RF-5.4 & RG-1): unauthorized keys are NEVER sent!
        if (perms.contains(CarePermission.CAN_VIEW_CHECKINS)) {
            body.put("todayCheckin", wellbeingFacade.getTodayStatus(seniorId));
        }
        if (perms.contains(CarePermission.CAN_VIEW_MEDICATIONS)) {
            LocalDate today = timeProvider.todayIn(ZoneId.of(senior.timezone()));
            body.put("todayDosesSummary", scheduleFacade.getTodayDosesSummary(seniorId, today));
            body.put("upcomingMedications", scheduleFacade.listActiveMedicationsSummary(seniorId));
        }
        if (perms.contains(CarePermission.CAN_VIEW_APPOINTMENTS)) {
            body.put("upcomingAppointments", scheduleFacade.listUpcomingAppointmentsSummary(seniorId));
        }

        List<Map<String, Object>> alerts = new ArrayList<>();
        if (perms.contains(CarePermission.RECEIVES_ABSENCE_ALERTS)) {
            alerts.addAll(wellbeingFacade.listOpenAbsenceAlertsForSenior(seniorId));
        }
        if (perms.contains(CarePermission.RECEIVES_MISSED_DOSE_ALERTS)) {
            notificationRepository.findByRecipientUserIdAndSeniorIdOrderByCreatedAtDesc(actor.userId(), seniorId).stream()
                    .filter(n -> "MISSED_DOSE".equals(n.getType()))
                    .forEach(n -> {
                        Map<String, Object> m = new LinkedHashMap<>();
                        m.put("id", n.getId());
                        m.put("alertType", "MISSED_DOSE");
                        m.put("title", n.getSafePushTitle());
                        m.put("body", n.getSafePushBody());
                        m.put("createdAt", n.getCreatedAt().toString());
                        alerts.add(m);
                    });
        }
        body.put("openAlerts", alerts);

        body.put(
                "openAssistanceRequests",
                perms.contains(CarePermission.RECEIVES_HELP_REQUESTS)
                        ? assistanceFacade.listOpenRequestsSummaryForSenior(seniorId)
                        : List.of()
        );
        body.put("pauseStatus", wellbeingFacade.getPauseStatus(seniorId));
        return body;
    }
}
