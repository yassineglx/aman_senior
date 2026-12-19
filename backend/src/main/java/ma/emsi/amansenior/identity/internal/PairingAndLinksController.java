package ma.emsi.amansenior.identity.internal;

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

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
class PairingAndLinksController {

    private final PairingService pairingService;

    PairingAndLinksController(PairingService pairingService) {
        this.pairingService = pairingService;
    }

    @PostMapping("/invitations")
    @ResponseStatus(HttpStatus.CREATED)
    PairingService.InvitationResponse createInvitation(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @RequestBody(required = false) PairingService.CreateInvitationRequest request
    ) {
        return pairingService.createInvitation(principal, request);
    }

    @GetMapping("/invitations/preview")
    PairingService.InvitationPreviewResponse previewInvitation(@RequestParam String code) {
        return pairingService.previewInvitation(code);
    }

    @PostMapping("/invitations/accept")
    PairingService.CareLinkResponse acceptInvitation(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @RequestBody PairingService.AcceptInvitationRequest request
    ) {
        return pairingService.acceptInvitation(principal, request);
    }

    @PostMapping("/auth/onboard-via-qr")
    @ResponseStatus(HttpStatus.CREATED)
    IdentityDtos.AuthTokensResponse onboardViaQr(@RequestBody PairingService.OnboardViaQrRequest request) {
        return pairingService.onboardViaQr(request);
    }

    @GetMapping("/links")
    List<PairingService.CareLinkResponse> listLinks(@AuthenticationPrincipal AuthenticatedPrincipal principal) {
        return pairingService.listLinks(principal);
    }

    @PostMapping("/links/{linkId}/confirm")
    PairingService.CareLinkResponse confirmLink(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @PathVariable UUID linkId,
            @RequestBody PairingService.ConfirmLinkRequest request
    ) {
        return pairingService.confirmLink(principal, linkId, request);
    }

    @PutMapping("/links/{linkId}/permissions")
    PairingService.CareLinkResponse updatePermissions(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @PathVariable UUID linkId,
            @RequestBody PairingService.PermissionsDto request
    ) {
        return pairingService.updatePermissions(principal, linkId, request);
    }

    @DeleteMapping("/links/{linkId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void revokeLink(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @PathVariable UUID linkId
    ) {
        pairingService.revokeLink(principal, linkId);
    }
}
