package ma.emsi.amansenior.platform.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

interface NotificationRepository extends JpaRepository<NotificationEntity, UUID> {
    List<NotificationEntity> findByRecipientUserIdOrderByCreatedAtDesc(UUID recipientUserId);

    List<NotificationEntity> findByRecipientUserIdAndReadAtIsNullOrderByCreatedAtDesc(UUID recipientUserId);

    List<NotificationEntity> findByRecipientUserIdAndSeniorIdOrderByCreatedAtDesc(UUID recipientUserId, UUID seniorId);
}
