package ma.emsi.amansenior.schedule.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface DoseEventRepository extends JpaRepository<DoseEventEntity, UUID> {
    Optional<DoseEventEntity> findByMedicationIdAndScheduledAt(UUID medicationId, Instant scheduledAt);

    List<DoseEventEntity> findBySeniorIdAndScheduledAtBetweenOrderByScheduledAtAsc(
            UUID seniorId, Instant from, Instant to
    );

    List<DoseEventEntity> findByStatusInAndMissedAlertTriggeredFalse(Collection<String> statuses);
}
