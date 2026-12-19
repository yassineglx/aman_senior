package ma.emsi.amansenior.schedule.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

interface AppointmentRepository extends JpaRepository<AppointmentEntity, UUID> {
    List<AppointmentEntity> findBySeniorIdOrderByScheduledAtAsc(UUID seniorId);

    List<AppointmentEntity> findBySeniorIdAndScheduledAtAfterOrderByScheduledAtAsc(UUID seniorId, Instant fromUtc);
}
