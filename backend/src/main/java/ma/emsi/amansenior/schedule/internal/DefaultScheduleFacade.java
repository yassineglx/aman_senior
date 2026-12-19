package ma.emsi.amansenior.schedule.internal;

import ma.emsi.amansenior.schedule.ScheduleFacade;
import org.springframework.stereotype.Service;

import java.util.Map;
import java.util.UUID;

@Service
class DefaultScheduleFacade implements ScheduleFacade {
    @Override
    public Map<String, Object> exportSeniorScheduleData(UUID seniorId) {
        return Map.of();
    }
}
