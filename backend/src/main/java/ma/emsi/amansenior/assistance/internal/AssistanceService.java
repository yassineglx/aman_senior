package ma.emsi.amansenior.assistance.internal;

import ma.emsi.amansenior.assistance.AssistanceRequestedEvent;
import ma.emsi.amansenior.assistance.AssistanceStatusUpdatedEvent;
import ma.emsi.amansenior.assistance.SosTriggeredEvent;
import ma.emsi.amansenior.identity.IdentityFacade;
import ma.emsi.amansenior.identity.LinkedCaregiverContactDto;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.CarePermission;
import ma.emsi.amansenior.shared.DigitNormalizer;
import ma.emsi.amansenior.shared.DomainException;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
class AssistanceService {

    private static final Set<String> HELP_CATEGORIES = Set.of("CALL_ME", "VISIT_ME", "GROCERIES", "OTHER");
    private static final Set<String> NEXT_STATUSES = Set.of("VUE", "ACCEPTEE", "TERMINEE", "ANNULEE");

    private final AssistanceRequestRepository requestRepository;
    private final IdentityFacade identityFacade;
    private final TimeProvider timeProvider;
    private final ApplicationEventPublisher eventPublisher;

    AssistanceService(
            AssistanceRequestRepository requestRepository,
            IdentityFacade identityFacade,
            TimeProvider timeProvider,
            ApplicationEventPublisher eventPublisher
    ) {
        this.requestRepository = requestRepository;
        this.identityFacade = identityFacade;
        this.timeProvider = timeProvider;
        this.eventPublisher = eventPublisher;
    }

    record ContactCardDto(
            UUID caregiverId,
            String fullName,
            String relationshipLabel,
            String phone,
            String whatsappUrl,
            int escalationRank
    ) {}

    record CreateAssistanceRequest(String category, String message) {}
    record SosRequest(String message) {}
    record UpdateStatusRequest(String status) {}

    record AssistanceRequestDto(
            UUID id,
            UUID seniorId,
            String category,
            boolean urgentSos,
            String message,
            String status,
            UUID acceptedBy,
            Instant acceptedAt,
            Instant completedAt,
            Instant cancelledAt,
            Instant createdAt
    ) {}

    @Transactional(readOnly = true)
    List<ContactCardDto> listContacts(AuthenticatedPrincipal actor, UUID seniorId) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_PERSONAL_DATA_BLINDNESS", "Admin cannot view family contacts");
        }
        if (actor.role() == Role.SENIOR && !actor.userId().equals(seniorId)) {
            throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Access denied");
        }
        if (actor.role() == Role.PROCHE) {
            identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.RECEIVES_HELP_REQUESTS);
        }
        List<LinkedCaregiverContactDto> linked = identityFacade.getActiveCaregiverContacts(seniorId);
        return linked.stream().map(c -> new ContactCardDto(
                c.caregiverId(),
                c.fullName(),
                c.relationshipLabel(),
                c.phone(),
                toWhatsappUrl(c.phone()),
                c.escalationRank()
        )).toList();
    }

    @Transactional
    AssistanceRequestDto createHelpRequest(AuthenticatedPrincipal actor, CreateAssistanceRequest req) {
        if (actor.role() != Role.SENIOR) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only seniors can send assistance requests");
        }
        String category = req.category() == null ? "OTHER" : req.category().toUpperCase();
        if (!HELP_CATEGORIES.contains(category)) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_CATEGORY", "Unsupported assistance category");
        }
        Instant now = timeProvider.now();
        AssistanceRequestEntity entity = new AssistanceRequestEntity();
        entity.setId(UUID.randomUUID());
        entity.setSeniorId(actor.userId());
        entity.setCategory(category);
        entity.setUrgentSos(false);
        entity.setMessage(req.message());
        entity.setStatus("ENVOYEE");
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        requestRepository.save(entity);

        List<UUID> recipients = identityFacade.getRankedAlertRecipientIds(actor.userId(), CarePermission.RECEIVES_HELP_REQUESTS);
        eventPublisher.publishEvent(new AssistanceRequestedEvent(entity.getId(), actor.userId(), category, recipients, now));
        return toDto(entity);
    }

    @Transactional
    AssistanceRequestDto triggerSos(AuthenticatedPrincipal actor, SosRequest req) {
        if (actor.role() != Role.SENIOR) {
            throw new DomainException(HttpStatus.FORBIDDEN, "SENIOR_ONLY", "Only seniors can trigger SOS");
        }
        Instant now = timeProvider.now();
        AssistanceRequestEntity entity = new AssistanceRequestEntity();
        entity.setId(UUID.randomUUID());
        entity.setSeniorId(actor.userId());
        entity.setCategory("SOS");
        entity.setUrgentSos(true);
        entity.setMessage(req == null ? null : req.message());
        entity.setStatus("ENVOYEE");
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        requestRepository.save(entity);

        List<UUID> recipients = identityFacade.getRankedAlertRecipientIds(actor.userId(), CarePermission.RECEIVES_HELP_REQUESTS);
        eventPublisher.publishEvent(new SosTriggeredEvent(entity.getId(), actor.userId(), recipients, now));
        return toDto(entity);
    }

    @Transactional(readOnly = true)
    List<AssistanceRequestDto> listRequests(AuthenticatedPrincipal actor, UUID seniorId) {
        if (actor.role() == Role.ADMIN) {
            throw new DomainException(HttpStatus.FORBIDDEN, "ADMIN_PERSONAL_DATA_BLINDNESS", "Admin denied");
        }
        if (actor.role() == Role.SENIOR) {
            return requestRepository.findBySeniorIdOrderByCreatedAtDesc(actor.userId()).stream().map(this::toDto).toList();
        }
        if (seniorId != null) {
            identityFacade.assertAccess(actor.userId(), actor.role(), seniorId, CarePermission.RECEIVES_HELP_REQUESTS);
            return requestRepository.findBySeniorIdOrderByCreatedAtDesc(seniorId).stream().map(this::toDto).toList();
        }
        List<AssistanceRequestDto> result = new ArrayList<>();
        for (UUID sid : identityFacade.getActiveSeniorIdsForCaregiver(actor.userId())) {
            if (identityFacade.getGrantedPermissions(actor.userId(), sid).contains(CarePermission.RECEIVES_HELP_REQUESTS)) {
                requestRepository.findBySeniorIdOrderByCreatedAtDesc(sid).stream().map(this::toDto).forEach(result::add);
            }
        }
        return result;
    }

    @Transactional
    AssistanceRequestDto updateStatus(AuthenticatedPrincipal actor, UUID requestId, UpdateStatusRequest req) {
        AssistanceRequestEntity entity = requestRepository.findById(requestId)
                .orElseThrow(() -> new DomainException(HttpStatus.NOT_FOUND, "REQUEST_NOT_FOUND", "Assistance request not found"));
        if (actor.role() == Role.SENIOR) {
            if (!entity.getSeniorId().equals(actor.userId())) {
                throw new DomainException(HttpStatus.FORBIDDEN, "PERMISSION_DENIED", "Access denied");
            }
        } else {
            identityFacade.assertAccess(actor.userId(), actor.role(), entity.getSeniorId(), CarePermission.RECEIVES_HELP_REQUESTS);
        }

        String next = req.status() == null ? "" : req.status().toUpperCase();
        if (!NEXT_STATUSES.contains(next)) {
            throw new DomainException(HttpStatus.BAD_REQUEST, "INVALID_STATUS", "Unsupported assistance status");
        }
        Instant now = timeProvider.now();
        entity.setStatus(next);
        if ("ACCEPTEE".equals(next) && entity.getAcceptedBy() == null) {
            entity.setAcceptedBy(actor.userId());
            entity.setAcceptedAt(now);
        } else if ("TERMINEE".equals(next)) {
            entity.setCompletedAt(now);
        } else if ("ANNULEE".equals(next)) {
            entity.setCancelledAt(now);
        }
        entity.setUpdatedAt(now);
        eventPublisher.publishEvent(new AssistanceStatusUpdatedEvent(entity.getId(), entity.getSeniorId(), next, actor.userId(), now));
        return toDto(entity);
    }

    private String toWhatsappUrl(String phone) {
        if (phone == null || phone.isBlank()) return null;
        String digits = DigitNormalizer.toAsciiDigits(phone).replaceAll("[^0-9]", "");
        return digits.isEmpty() ? null : "https://wa.me/" + digits;
    }

    private AssistanceRequestDto toDto(AssistanceRequestEntity e) {
        return new AssistanceRequestDto(
                e.getId(), e.getSeniorId(), e.getCategory(), e.isUrgentSos(), e.getMessage(),
                e.getStatus(), e.getAcceptedBy(), e.getAcceptedAt(), e.getCompletedAt(),
                e.getCancelledAt(), e.getCreatedAt()
        );
    }
}
