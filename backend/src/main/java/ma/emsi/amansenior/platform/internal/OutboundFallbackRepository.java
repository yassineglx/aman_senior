package ma.emsi.amansenior.platform.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

interface OutboundFallbackRepository extends JpaRepository<OutboundFallbackMessageEntity, UUID> {
    List<OutboundFallbackMessageEntity> findTop50ByOrderByCreatedAtDesc();

    long deleteByCreatedAtBefore(Instant cutoff);
}
