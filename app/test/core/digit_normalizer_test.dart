import 'package:aman_senior/core/voice_a11y/digit_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes Eastern Arabic-Indic and Persian digits to ASCII', () {
    expect(DigitNormalizer.toAsciiDigits('١٢٣٤'), equals('1234'));
    expect(DigitNormalizer.toAsciiDigits('+٢١٢٦٠٠٠٠٠٠٠١'), equals('+212600000001'));
    expect(DigitNormalizer.toAsciiDigits('۹۸۷۶۵۴۳۲۱۰'), equals('9876543210'));
  });
}
