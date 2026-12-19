package ma.emsi.amansenior.identity.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface CareLinkRepository extends JpaRepository<CareLinkEntity, UUID> {
    List<CareLinkEntity> findBySeniorIdOrderByEscalationRankAsc(UUID seniorId);

    List<CareLinkEntity> findBySeniorIdAndStatusOrderByEscalationRankAsc(UUID seniorId, String status);

    List<CareLinkEntity> findByCaregiverIdAndStatusIn(UUID caregiverId, List<String> statuses);

    Optional<CareLinkEntity> findFirstBySeniorIdAndCaregiverIdAndStatusIn(UUID seniorId, UUID caregiverId, List<String> statuses);

    long countBySeniorIdAndStatus(UUID seniorId, String status);
}
