package ma.emsi.amansenior.assistance.internal;

import ma.emsi.amansenior.assistance.AssistanceFacade;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
class DefaultAssistanceFacade implements AssistanceFacade {

    private final AssistanceRequestRepository requestRepository;

    DefaultAssistanceFacade(AssistanceRequestRepository requestRepository) {
        this.requestRepository = requestRepository;
    }

    @Override
    @Transactional(readOnly = true)
    public List<UUID> getActiveRequestIdsForSenior(UUID seniorId) {
        return requestRepository.findBySeniorIdAndStatusInOrderByCreatedAtDesc(
                        seniorId, List.of("ENVOYEE", "VUE", "ACCEPTEE"))
                .stream().map(AssistanceRequestEntity::getId).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<Map<String, Object>> listOpenRequestsSummaryForSenior(UUID seniorId) {
        return requestRepository.findBySeniorIdAndStatusInOrderByCreatedAtDesc(
                        seniorId, List.of("ENVOYEE", "VUE", "ACCEPTEE"))
                .stream().map(e -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", e.getId());
                    m.put("category", e.getCategory());
                    m.put("urgentSos", e.isUrgentSos());
                    m.put("status", e.getStatus());
                    m.put("acceptedBy", e.getAcceptedBy());
                    m.put("createdAt", e.getCreatedAt().toString());
                    return m;
                }).toList();
    }
}
