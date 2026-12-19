package ma.emsi.amansenior.schedule.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

interface EntityRevisionRepository extends JpaRepository<EntityRevisionEntity, UUID> {
    List<EntityRevisionEntity> findByEntityTypeAndEntityIdOrderByCreatedAtDesc(String entityType, UUID entityId);
}
