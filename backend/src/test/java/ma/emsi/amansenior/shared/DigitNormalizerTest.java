package ma.emsi.amansenior.shared;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class DigitNormalizerTest {

    @Test
    void normalizesEasternArabicAndPersianNumeralsToAscii() {
        assertThat(DigitNormalizer.toAsciiDigits("١٢٣٤")).isEqualTo("1234");
        assertThat(DigitNormalizer.toAsciiDigits("+٢١٢٦٠٠٠٠٠٠٠١")).isEqualTo("+212600000001");
        assertThat(DigitNormalizer.toAsciiDigits("۹۸۷۶۵۴۳۲۱۰")).isEqualTo("9876543210");
        assertThat(DigitNormalizer.toAsciiDigits(null)).isNull();
    }
}
