package ma.emsi.amansenior.shared;

/**
 * Normalizes Eastern Arabic-Indic (٠..٩) and Persian/Extended Arabic (۰..۹) numerals
 * to ASCII (0..9) for PINs, phone numbers, and 8-char invitation inputs.
 */
public final class DigitNormalizer {

    private DigitNormalizer() {
    }

    public static String toAsciiDigits(String input) {
        if (input == null || input.isEmpty()) {
            return input;
        }
        StringBuilder sb = new StringBuilder(input.length());
        for (int i = 0; i < input.length(); i++) {
            char c = input.charAt(i);
            if (c >= '\u0660' && c <= '\u0669') {
                sb.append((char) ('0' + (c - '\u0660')));
            } else if (c >= '\u06F0' && c <= '\u06F9') {
                sb.append((char) ('0' + (c - '\u06F0')));
            } else {
                sb.append(c);
            }
        }
        return sb.toString();
    }
}
