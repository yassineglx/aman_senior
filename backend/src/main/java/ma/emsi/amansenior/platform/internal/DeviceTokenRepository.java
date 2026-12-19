package ma.emsi.amansenior.platform.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface DeviceTokenRepository extends JpaRepository<DeviceTokenEntity, UUID> {
    Optional<DeviceTokenEntity> findByFcmToken(String fcmToken);

    List<DeviceTokenEntity> findByUserId(UUID userId);
}
