package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.shared.TimeProvider;
import net.javacrumbs.shedlock.spring.annotation.SchedulerLock;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * Exponential backoff retry worker for FAILED notifications (+30s, +2m, +10m, max 3 retries — RF-6.3).
 */
@Component
class NotificationRetryJob {

    private static final short MAX_RETRIES = 3;
    private static final Duration[] BACKOFF = {
            Duration.ofSeconds(30),
            Duration.ofMinutes(2),
            Duration.ofMinutes(10)
    };

    private final NotificationRepository notificationRepository;
    private final SseAndFcmPushHub pushHub;
    private final TimeProvider timeProvider;

    NotificationRetryJob(
            NotificationRepository notificationRepository,
            SseAndFcmPushHub pushHub,
            TimeProvider timeProvider
    ) {
        this.notificationRepository = notificationRepository;
        this.pushHub = pushHub;
        this.timeProvider = timeProvider;
    }

    @Scheduled(fixedDelay = 60_000L)
    @SchedulerLock(name = "platform_notification_retry", lockAtMostFor = "PT50S")
    @Transactional
    int processFailedRetries() {
        Instant now = timeProvider.now();
        List<NotificationEntity> due = notificationRepository
                .findByDeliveryStatusAndRetryCountLessThanAndNextRetryAtLessThanEqual("FAILED", MAX_RETRIES, now);
        int retried = 0;
        for (NotificationEntity n : due) {
            short nextAttempt = (short) (n.getRetryCount() + 1);
            n.setRetryCount(nextAttempt);
            try {
                pushHub.push(n.getRecipientUserId(), n);
                n.setDeliveryStatus("SENT");
                n.setNextRetryAt(null);
            } catch (Exception ex) {
                Duration wait = BACKOFF[Math.min(nextAttempt - 1, BACKOFF.length - 1)];
                n.setDeliveryStatus("FAILED");
                n.setNextRetryAt(now.plus(wait));
            }
            notificationRepository.save(n);
            retried++;
        }
        return retried;
    }
}
