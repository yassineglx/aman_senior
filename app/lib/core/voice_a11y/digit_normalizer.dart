class DigitNormalizer {
  const DigitNormalizer._();

  /// Normalizes Eastern Arabic-Indic (٠..٩) and Persian (۰..۹) digits to ASCII (0..9).
  static String toAsciiDigits(String input) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x30 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x30 + (rune - 0x06F0));
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}
