package ma.emsi.amansenior.shared;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SensitiveStringConverterTest {

    private static final String TEST_KEY = "0123456789ABCDEF0123456789ABCDEF";

    @Test
    void encryptsWithDistinctIvAndDecryptsArabicAndFrenchLosslessly() {
        SensitiveStringConverter converter = new SensitiveStringConverter(TEST_KEY);
        String original = "Simvastatine 5 mg — دواء المساء";

        String cipher1 = converter.convertToDatabaseColumn(original);
        String cipher2 = converter.convertToDatabaseColumn(original);

        assertThat(cipher1).startsWith("v1:").isNotEqualTo(cipher2).doesNotContain("Simvastatine");
        assertThat(converter.convertToEntityAttribute(cipher1)).isEqualTo(original);
        assertThat(converter.convertToEntityAttribute(cipher2)).isEqualTo(original);
        assertThat(converter.convertToDatabaseColumn(null)).isNull();
    }

    @Test
    void rejectsTamperedCiphertext() {
        SensitiveStringConverter converter = new SensitiveStringConverter(TEST_KEY);
        String cipher = converter.convertToDatabaseColumn("Cardiologie CHU");
        String tampered = cipher.substring(0, cipher.length() - 3) + "XYZ";

        assertThatThrownBy(() -> converter.convertToEntityAttribute(tampered))
                .isInstanceOf(IllegalStateException.class);
    }
}
