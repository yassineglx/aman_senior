package ma.emsi.amansenior.assistance;

import java.util.List;
import java.util.UUID;

public interface AssistanceFacade {
    List<UUID> getActiveRequestIdsForSenior(UUID seniorId);
}
