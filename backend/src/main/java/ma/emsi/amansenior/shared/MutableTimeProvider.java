package ma.emsi.amansenior.shared;

import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;
import java.util.concurrent.atomic.AtomicReference;

@Component
public class MutableTimeProvider implements TimeProvider {

    private final AtomicReference<Duration> offset = new AtomicReference<>(Duration.ZERO);

    @Override
    public Instant now() {
        return Instant.now().plus(offset.get());
    }

    public Instant advanceBy(Duration delta) {
        Duration updated = offset.updateAndGet(cur -> cur.plus(delta));
        return Instant.now().plus(updated);
    }

    public void reset() {
        offset.set(Duration.ZERO);
    }
}
