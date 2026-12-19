package ma.emsi.amansenior.wellbeing.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

interface WellbeingSettingsRepository extends JpaRepository<WellbeingSettingsEntity, UUID> {
}
