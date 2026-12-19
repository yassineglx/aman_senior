package ma.emsi.amansenior.wellbeing.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface DailyCheckinRepository extends JpaRepository<DailyCheckinEntity, UUID> {
    Optional<DailyCheckinEntity> findBySeniorIdAndLocalDate(UUID seniorId, LocalDate localDate);

    List<DailyCheckinEntity> findBySeniorIdAndLocalDateBetweenOrderByLocalDateDesc(
            UUID seniorId, LocalDate from, LocalDate to
    );

    long deleteByLocalDateBefore(LocalDate cutoffDate);
}
