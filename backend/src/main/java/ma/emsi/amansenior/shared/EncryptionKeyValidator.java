package ma.emsi.amansenior.shared;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;
import java.util.Set;

@Component
public class EncryptionKeyValidator {

    public static final String DEV_DEFAULT_PLACEHOLDER = "DEV_ONLY_32_BYTE_KEY_DO_NOT_USE_IN_PROD!!";
    private static final Set<String> NON_PROD_PROFILES = Set.of("dev", "demo", "test", "local");

    public EncryptionKeyValidator(
            @Value("${app.security.field-encryption-key:}") String configuredKey,
            Environment environment
    ) {
        validateKeyForProfiles(configuredKey, Arrays.asList(environment.getActiveProfiles()));
    }

    public static void validateKeyForProfiles(String key, List<String> activeProfiles) {
        boolean isNonProd = activeProfiles != null
                && !activeProfiles.isEmpty()
                && activeProfiles.stream().anyMatch(NON_PROD_PROFILES::contains);

        if (key == null || key.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new IllegalStateException(
                    "FATAL: APP_FIELD_ENCRYPTION_KEY must be at least 32 UTF-8 bytes for AES-256-GCM."
            );
        }

        if (!isNonProd && DEV_DEFAULT_PLACEHOLDER.equals(key)) {
            throw new IllegalStateException(
                    "FATAL: Refusing to start in production mode using dev default APP_FIELD_ENCRYPTION_KEY!"
            );
        }
    }
}
