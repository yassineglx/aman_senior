package ma.emsi.amansenior.assistance.internal;

import ma.emsi.amansenior.assistance.AssistanceFacade;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.UUID;

@Service
class DefaultAssistanceFacade implements AssistanceFacade {
    @Override
    public List<UUID> getActiveRequestIdsForSenior(UUID seniorId) {
        return List.of();
    }
}
