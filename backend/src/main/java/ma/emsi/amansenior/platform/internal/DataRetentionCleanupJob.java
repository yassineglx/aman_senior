package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.shared.TimeProvider;
import ma.emsi.amansenior.wellbeing.WellbeingFacade;
import net.javacrumbs.shedlock.spring.annotation.SchedulerLock;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

/**
 * CNDP Law 09-08 365-day retention cleanup worker.
 */
@Component
class DataRetentionCleanupJob {

    private static final int RETENTION_DAYS = 365;

    private final NotificationRepository notificationRepository;
    private final OutboundFallbackRepository fallbackRepository;
    private final WellbeingFacade wellbeingFacade;
    private final TimeProvider timeProvider;

    DataRetentionCleanupJob(
            NotificationRepository notificationRepository,
            OutboundFallbackRepository fallbackRepository,
            WellbeingFacade wellbeingFacade,
            TimeProvider timeProvider
    ) {
        this.notificationRepository = notificationRepository;
        this.fallbackRepository = fallbackRepository;
        this.wellbeingFacade = wellbeingFacade;
        this.timeProvider = timeProvider;
    }

    @Scheduled(cron = "0 15 3 * * *")
    @SchedulerLock(name = "platform_cndp_retention_purge", lockAtMostFor = "PT10M")
    @Transactional
    long purgeExpiredRecords() {
        Instant cutoffInstant = timeProvider.now().minus(Duration.ofDays(RETENTION_DAYS));
        LocalDate cutoffDate = cutoffInstant.atZone(ZoneOffset.UTC).toLocalDate();
        long deletedFallbacks = fallbackRepository.deleteByCreatedAtBefore(cutoffInstant);
        long deletedNotifications = notificationRepository.deleteByCreatedAtBefore(cutoffInstant);
        long deletedCheckins = wellbeingFacade.purgeCheckinsOlderThan(cutoffDate);
        return deletedFallbacks + deletedNotifications + deletedCheckins;
    }
}
