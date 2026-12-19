package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.identity.VerificationCodeSink;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Records the latest verification code in memory for automated tests and dispatches
 * real SMTP email via Mailpit/SMTP whenever spring.mail.host is configured.
 */
@Component
class InMemoryVerificationCodeSink implements VerificationCodeSink {

    private static final Logger log = LoggerFactory.getLogger(InMemoryVerificationCodeSink.class);
    private final ConcurrentHashMap<String, String> lastCodes = new ConcurrentHashMap<>();
    private final ObjectProvider<JavaMailSender> mailSenderProvider;
    private final String mailHost;
    private final String mailFrom;

    InMemoryVerificationCodeSink(
            ObjectProvider<JavaMailSender> mailSenderProvider,
            @Value("${spring.mail.host:}") String mailHost,
            @Value("${app.mail.from:noreply@amansenior.ma}") String mailFrom
    ) {
        this.mailSenderProvider = mailSenderProvider;
        this.mailHost = mailHost;
        this.mailFrom = mailFrom;
    }

    @Override
    public void sendCode(String email, String sixDigitCode) {
        lastCodes.put(email.toLowerCase(), sixDigitCode);
        JavaMailSender sender = mailSenderProvider.getIfAvailable();
        if (sender != null && mailHost != null && !mailHost.isBlank()) {
            try {
                SimpleMailMessage msg = new SimpleMailMessage();
                msg.setFrom(mailFrom);
                msg.setTo(email);
                msg.setSubject("Aman Senior — Code de vérification / رمز التحقق");
                msg.setText(
                        "Bonjour,\n\nVotre code de vérification Aman Senior est : " + sixDigitCode
                                + "\n\nمرحباً، رمز التحقق الخاص بك في أمان سينيور هو: " + sixDigitCode
                                + "\n\nCe code expire dans 24 heures."
                );
                sender.send(msg);
                log.info("Verification email sent via SMTP ({}) to {}", mailHost, email);
                return;
            } catch (Exception ex) {
                log.warn("SMTP verification send failed for {} ({}); code retained in dev sink", email, ex.getMessage());
            }
        }
        log.info("Verification code dispatched to {} (configure SPRING_MAIL_HOST / Mailpit for SMTP delivery)", email);
    }

    @Override
    public Optional<String> getLastCodeFor(String email) {
        if (email == null) {
            return Optional.empty();
        }
        return Optional.ofNullable(lastCodes.get(email.toLowerCase()));
    }
}
