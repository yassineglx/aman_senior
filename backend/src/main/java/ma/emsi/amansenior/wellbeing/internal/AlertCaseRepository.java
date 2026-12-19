package ma.emsi.amansenior.wellbeing.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface AlertCaseRepository extends JpaRepository<AlertCaseEntity, UUID> {
    Optional<AlertCaseEntity> findBySeniorIdAndLocalDateAndAlertType(UUID seniorId, LocalDate localDate, String alertType);

    List<AlertCaseEntity> findBySeniorIdAndStatusIn(UUID seniorId, Collection<String> statuses);

    List<AlertCaseEntity> findByStatus(String status);
}
