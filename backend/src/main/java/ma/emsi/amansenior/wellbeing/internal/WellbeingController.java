package ma.emsi.amansenior.wellbeing.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
class WellbeingController {

    private final WellbeingService wellbeingService;

    WellbeingController(WellbeingService wellbeingService) {
        this.wellbeingService = wellbeingService;
    }

    @PostMapping("/seniors/{seniorId}/checkins")
    WellbeingService.CheckinResponse confirmCheckin(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestBody(required = false) WellbeingService.CheckinRequest request
    ) {
        return wellbeingService.confirmCheckin(actor, seniorId, request);
    }

    @DeleteMapping("/seniors/{seniorId}/checkins/today")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void undoTodayCheckin(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        wellbeingService.undoTodayCheckin(actor, seniorId);
    }

    @GetMapping("/seniors/{seniorId}/checkins")
    List<WellbeingService.CheckinResponse> listCheckins(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to
    ) {
        return wellbeingService.listCheckins(actor, seniorId, from, to);
    }

    @GetMapping("/seniors/{seniorId}/wellbeing-settings")
    WellbeingService.WellbeingSettingsDto getSettings(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        return wellbeingService.getSettings(actor, seniorId);
    }

    @PutMapping("/seniors/{seniorId}/wellbeing-settings")
    WellbeingService.WellbeingSettingsDto updateSettings(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestBody WellbeingService.WellbeingSettingsDto request
    ) {
        return wellbeingService.updateSettings(actor, seniorId, request);
    }

    @PostMapping("/alerts/{alertId}/acknowledge")
    WellbeingService.AlertCaseDto acknowledge(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID alertId
    ) {
        return wellbeingService.acknowledgeAlert(actor, alertId);
    }

    @PostMapping("/alerts/{alertId}/resolve")
    WellbeingService.AlertCaseDto resolve(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID alertId,
            @RequestBody(required = false) WellbeingService.ResolveAlertRequest request
    ) {
        return wellbeingService.resolveAlert(actor, alertId, request);
    }
}
