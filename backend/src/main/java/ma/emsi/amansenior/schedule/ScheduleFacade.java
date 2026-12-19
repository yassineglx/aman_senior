package ma.emsi.amansenior.schedule;

import java.util.Map;
import java.util.UUID;

public interface ScheduleFacade {
    Map<String, Object> exportSeniorScheduleData(UUID seniorId);
}
