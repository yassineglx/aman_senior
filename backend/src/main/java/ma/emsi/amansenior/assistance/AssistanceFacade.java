package ma.emsi.amansenior.assistance;

import java.util.List;
import java.util.Map;
import java.util.UUID;

public interface AssistanceFacade {
    List<UUID> getActiveRequestIdsForSenior(UUID seniorId);

    List<Map<String, Object>> listOpenRequestsSummaryForSenior(UUID seniorId);
}
