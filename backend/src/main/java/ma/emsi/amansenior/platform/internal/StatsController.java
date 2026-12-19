package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.schedule.ScheduleFacade;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.wellbeing.WellbeingFacade;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/seniors/{seniorId}/stats")
class StatsController {

    private final IdentityFacade identityFacade;
    private final ScheduleFacade scheduleFacade;
    private final WellbeingFacade wellbeingFacade;

    StatsController(
            IdentityFacade identityFacade,
            ScheduleFacade scheduleFacade,
            WellbeingFacade wellbeingFacade
    ) {
        this.identityFacade = identityFacade;
        this.scheduleFacade = scheduleFacade;
        this.wellbeingFacade = wellbeingFacade;
    }

    @GetMapping
    Map<String, Object> getPermissionFilteredStats(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestParam(defaultValue = "7") int days
    ) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_PERSONAL_DATA_BLINDNESS", "ADMIN has zero access to personal stats");
        }
        identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, null);

        int window = days == 30 ? 30 : 7;
        boolean isSelfSenior = actor.role() == Role.SENIOR && actor.userId().equals(seniorId);
        Set<CarePermission> perms = isSelfSenior
                ? Set.of(CarePermission.CAN_VIEW_MEDICATIONS, CarePermission.CAN_VIEW_CHECKINS)
                : identityFacade.getGrantedPermissions(actor.userId(), seniorId);

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("seniorId", seniorId);
        body.put("days", window);
        // RF-5.4 strict omission: unpermitted sections are NEVER serialized!
        if (perms.contains(CarePermission.CAN_VIEW_MEDICATIONS)) {
            body.put("medicationAdherence", scheduleFacade.computeAdherenceStats(seniorId, window));
        }
        if (perms.contains(CarePermission.CAN_VIEW_CHECKINS)) {
            body.put("checkinRegularity", wellbeingFacade.computeCheckinStats(seniorId, window));
        }
        return body;
    }
}
