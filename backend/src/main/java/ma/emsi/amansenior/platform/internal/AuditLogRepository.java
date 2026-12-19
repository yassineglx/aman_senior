package ma.emsi.amansenior.platform.internal;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

interface AuditLogRepository extends JpaRepository<AuditLogEntity, UUID> {
}
