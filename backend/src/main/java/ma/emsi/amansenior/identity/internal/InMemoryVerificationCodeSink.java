package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.VerificationCodeSink;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

@Component
class InMemoryVerificationCodeSink implements VerificationCodeSink {

    private static final Logger log = LoggerFactory.getLogger(InMemoryVerificationCodeSink.class);
    private final ConcurrentHashMap<String, String> lastCodes = new ConcurrentHashMap<>();

    @Override
    public void sendCode(String email, String sixDigitCode) {
        lastCodes.put(email.toLowerCase(), sixDigitCode);
        log.info("Verification code dispatched to {} (configure Mailpit/SMTP in dev/prod)", email);
    }

    @Override
    public Optional<String> getLastCodeFor(String email) {
        if (email == null) {
            return Optional.empty();
        }
        return Optional.ofNullable(lastCodes.get(email.toLowerCase()));
    }
}
