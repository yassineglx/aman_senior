package ma.emsi.amansenior.shared;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class EncryptionKeyValidatorTest {

    @Test
    void refusesStartupInProdWhenUsingDevDefaultOrShortKey() {
        assertThatThrownBy(() -> EncryptionKeyValidator.validateKeyForProfiles(
                EncryptionKeyValidator.DEV_DEFAULT_PLACEHOLDER,
                List.of("prod")
        )).isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("APP_FIELD_ENCRYPTION_KEY");

        assertThatThrownBy(() -> EncryptionKeyValidator.validateKeyForProfiles(
                "too-short-key",
                List.of("prod")
        )).isInstanceOf(IllegalStateException.class);

        assertThatThrownBy(() -> EncryptionKeyValidator.validateKeyForProfiles(
                "",
                List.of() // Empty profile list defaults to non-dev strict mode!
        )).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void allowsDevDefaultInDevDemoOrTestAndAllowsStrongKeyInProd() {
        assertThatCode(() -> EncryptionKeyValidator.validateKeyForProfiles(
                EncryptionKeyValidator.DEV_DEFAULT_PLACEHOLDER,
                List.of("dev", "demo")
        )).doesNotThrowAnyException();

        assertThatCode(() -> EncryptionKeyValidator.validateKeyForProfiles(
                "STRONG_PROD_32_BYTE_AES_KEY_2027_MA!",
                List.of("prod")
        )).doesNotThrowAnyException();
    }
}
