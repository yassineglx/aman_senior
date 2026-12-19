package ma.emsi.amansenior;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.modulith.core.ApplicationModules;
import org.springframework.test.context.ActiveProfiles;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@ActiveProfiles("test")
class ModulithArchitectureTest {

    @Test
    void verifiesDeepModuleBoundariesAndZeroInternalLeaks() {
        ApplicationModules modules = ApplicationModules.of(AmanSeniorApplication.class);
        modules.verify();

        assertThat(modules.stream().map(m -> m.getIdentifier().toString()))
                .contains("shared", "identity", "schedule", "wellbeing", "assistance", "platform");
    }
}
