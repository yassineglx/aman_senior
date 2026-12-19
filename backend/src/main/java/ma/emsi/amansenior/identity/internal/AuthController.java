package ma.emsi.amansenior.identity.internal;

import jakarta.validation.Valid;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/auth")
class AuthController {

    private final IdentityService identityService;

    AuthController(IdentityService identityService) {
        this.identityService = identityService;
    }

    @PostMapping("/register/senior")
    @ResponseStatus(HttpStatus.CREATED)
    IdentityDtos.AuthTokensResponse registerSenior(@Valid @RequestBody IdentityDtos.RegisterSeniorRequest request) {
        return identityService.registerSenior(request);
    }

    @PostMapping("/register/caregiver")
    @ResponseStatus(HttpStatus.CREATED)
    IdentityDtos.CaregiverRegistrationResponse registerCaregiver(
            @Valid @RequestBody IdentityDtos.RegisterCaregiverRequest request
    ) {
        return identityService.registerCaregiver(request);
    }

    @PostMapping("/verify-email")
    Map<String, Object> verifyEmail(@Valid @RequestBody IdentityDtos.VerifyEmailRequest request) {
        identityService.verifyEmail(request);
        return Map.of("verified", true);
    }

    @PostMapping("/login")
    IdentityDtos.AuthTokensResponse login(@Valid @RequestBody IdentityDtos.LoginRequest request) {
        return identityService.login(request);
    }

    @PostMapping("/refresh")
    IdentityDtos.AuthTokensResponse refresh(@Valid @RequestBody IdentityDtos.RefreshRequest request) {
        return identityService.refresh(request);
    }

    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void logout(
            @AuthenticationPrincipal AuthenticatedPrincipal principal,
            @RequestBody(required = false) IdentityDtos.LogoutRequest request
    ) {
        identityService.logout(principal.userId(), request == null ? null : request.refreshToken());
    }
}
