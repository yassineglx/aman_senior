package ma.emsi.amansenior.identity.internal;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import ma.emsi.amansenior.shared.Role;

import java.math.BigDecimal;
import java.util.UUID;

final class IdentityDtos {

    private IdentityDtos() {
    }

    record RegisterSeniorRequest(
            @NotBlank @Size(max = 120) String fullName,
            @NotBlank @Size(max = 24) String phone,
            @NotBlank @Size(min = 4, max = 6) String pin,
            Short birthYear,
            String preferredLocale,
            BigDecimal fontScale,
            String emergencyContactPhone,
            @AssertTrue(message = "CNDP consent is required") boolean cndpConsentAccepted
    ) {
    }

    record RegisterCaregiverRequest(
            @NotBlank @Size(max = 120) String fullName,
            @NotBlank @Email @Size(max = 160) String email,
            @Size(max = 24) String phone,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 64) String relationshipLabel,
            String preferredLocale,
            @AssertTrue(message = "CNDP consent is required") boolean cndpConsentAccepted
    ) {
    }

    record CaregiverRegistrationResponse(
            UUID userId,
            String email,
            boolean verificationRequired
    ) {
    }

    record VerifyEmailRequest(
            @NotBlank @Email String email,
            @NotBlank String code
    ) {
    }

    record LoginRequest(
            @NotBlank String identifier,
            @NotBlank String secret
    ) {
    }

    record RefreshRequest(@NotBlank String refreshToken) {
    }

    record LogoutRequest(String refreshToken) {
    }

    record UpdateProfileRequest(
            @Size(max = 120) String fullName,
            Short birthYear,
            String relationshipLabel,
            String emergencyContactPhone,
            String preferredLocale,
            BigDecimal fontScale,
            String themeMode,
            String timezone
    ) {
    }

    record DeleteAccountRequest(@NotBlank String confirmationSecret) {
    }

    record UserProfileResponse(
            UUID id,
            Role role,
            String fullName,
            String phone,
            String email,
            String preferredLocale,
            BigDecimal fontScale,
            String themeMode,
            String timezone,
            boolean disclaimerAccepted,
            String relationshipLabel,
            String emergencyContactPhone,
            Short birthYear
    ) {
        static UserProfileResponse from(UserEntity u) {
            return new UserProfileResponse(
                    u.getId(),
                    u.getRole(),
                    u.getFullName(),
                    u.getPhone(),
                    u.getEmail(),
                    u.getPreferredLocale(),
                    u.getFontScale(),
                    u.getThemeMode(),
                    u.getTimezone(),
                    u.getDisclaimerAcceptedAt() != null,
                    u.getRelationshipLabel(),
                    u.getEmergencyContactPhone(),
                    u.getBirthYear()
            );
        }
    }

    record AuthTokensResponse(
            String accessToken,
            String refreshToken,
            UserProfileResponse user
    ) {
    }
}
