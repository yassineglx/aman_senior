package ma.emsi.amansenior.assistance.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
class ContactsAndAssistanceController {

    private final AssistanceService assistanceService;

    ContactsAndAssistanceController(AssistanceService assistanceService) {
        this.assistanceService = assistanceService;
    }

    @GetMapping("/seniors/{seniorId}/contacts")
    List<AssistanceService.ContactCardDto> listContacts(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        return assistanceService.listContacts(actor, seniorId);
    }

    @GetMapping("/assistance-requests")
    List<AssistanceService.AssistanceRequestDto> listRequests(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestParam(required = false) UUID seniorId
    ) {
        return assistanceService.listRequests(actor, seniorId);
    }

    @PostMapping("/assistance-requests")
    @ResponseStatus(HttpStatus.CREATED)
    AssistanceService.AssistanceRequestDto createHelp(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestBody AssistanceService.CreateAssistanceRequest request
    ) {
        return assistanceService.createHelpRequest(actor, request);
    }

    @PostMapping("/sos")
    @ResponseStatus(HttpStatus.CREATED)
    AssistanceService.AssistanceRequestDto triggerSos(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestBody(required = false) AssistanceService.SosRequest request
    ) {
        return assistanceService.triggerSos(actor, request);
    }

    @PutMapping("/assistance-requests/{requestId}/status")
    AssistanceService.AssistanceRequestDto updateStatus(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID requestId,
            @RequestBody AssistanceService.UpdateStatusRequest request
    ) {
        return assistanceService.updateStatus(actor, requestId, request);
    }
}
