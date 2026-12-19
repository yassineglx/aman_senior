package ma.emsi.amansenior.identity.internal;

import jakarta.validation.Valid;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/users/me")
class UserProfileController {

    private final IdentityService identityService;

    UserProfileController(IdentityService identityService) {
        this.identityService = identityService;
    }

    @GetMapping
    IdentityDtos.UserProfileResponse getMe(@AuthenticationPrincipal AuthenticatedPrincipal principal) {
        return identityService.getProfile(principal.userId());
    }

    @PutMapping
    IdentityDtos.UserProfileResponse updateMe(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @Valid @RequestBody IdentityDtos.UpdateProfileRequest request
    ) {
        return identityService.updateProfile(principal.userId(), request);
    }

    @PostMapping("/accept-disclaimer")
    IdentityDtos.UserProfileResponse acceptDisclaimer(@AuthenticationPrincipal AuthenticatedPrincipal principal) {
        return identityService.acceptDisclaimer(principal.userId());
    }

    @GetMapping("/export")
    Map<String, Object> exportMyData(@AuthenticationPrincipal AuthenticatedPrincipal principal) {
        return identityService.exportUserData(principal.userId());
    }

    @DeleteMapping
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteMe(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @Valid @RequestBody IdentityDtos.DeleteAccountRequest request
    ) {
        identityService.deleteAndAnonymize(principal.userId(), request.confirmationSecret());
    }
}
