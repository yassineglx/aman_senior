package ma.emsi.amansenior.assistance.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

interface AssistanceRequestRepository extends JpaRepository<AssistanceRequestEntity, UUID> {
    List<AssistanceRequestEntity> findBySeniorIdAndStatusInOrderByCreatedAtDesc(UUID seniorId, Collection<String> statuses);

    List<AssistanceRequestEntity> findBySeniorIdOrderByCreatedAtDesc(UUID seniorId);
}
