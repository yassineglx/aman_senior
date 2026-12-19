package ma.emsi.amansenior.schedule.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

interface MedicationRepository extends JpaRepository<MedicationEntity, UUID> {
    List<MedicationEntity> findBySeniorIdAndActiveTrueOrderByCreatedAtAsc(UUID seniorId);

    List<MedicationEntity> findBySeniorIdOrderByCreatedAtAsc(UUID seniorId);
}
