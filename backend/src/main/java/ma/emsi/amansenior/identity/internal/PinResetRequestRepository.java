package ma.emsi.amansenior.identity.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

interface PinResetRequestRepository extends JpaRepository<PinResetRequestEntity, UUID> {
    List<PinResetRequestEntity> findBySeniorIdInAndStatusOrderByCreatedAtDesc(List<UUID> seniorIds, String status);
}
