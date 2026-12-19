package ma.emsi.amansenior.identity;

import java.util.Optional;

public interface VerificationCodeSink {
    void sendCode(String email, String sixDigitCode);

    Optional<String> getLastCodeFor(String email);
}
