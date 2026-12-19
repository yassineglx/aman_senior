package ma.emsi.amansenior;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * QA-01: Real PostgreSQL 16 Testcontainers verification (auto-runs in CI & Docker-equipped machines;
 * gracefully skipped on zero-Docker developer laptops per AGENTS.md §2.10).
 */
@Testcontainers(disabledWithoutDocker = true)
@SpringBootTest(properties = {
        "spring.flyway.enabled=true",
        "spring.flyway.out-of-order=true",
        "app.security.field-encryption-key=PROD_TEST_32_BYTE_AES_GCM_KEY_FOR_POSTGRES_16!",
        "app.security.jwt-secret=test-jwt-secret-key-at-least-32-bytes-long-for-hmac-sha256"
})
@AutoConfigureMockMvc
class ZeroLeakPostgresContainerTest {

    @Container
    static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("aman_senior_it")
            .withUsername("aman")
            .withPassword("aman_it_pwd");

    @DynamicPropertySource
    static void configureDatasource(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
        registry.add("spring.datasource.driver-class-name", () -> "org.postgresql.Driver");
    }

    @Autowired private MockMvc mockMvc;
    @Autowired private JdbcTemplate jdbcTemplate;

    @Test
    void appliesAllDisjointFlywayMigrationsCleanlyOnPostgreSql16() throws Exception {
        Integer applied = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM flyway_schema_history WHERE success = TRUE",
                Integer.class
        );
        assertThat(applied).isGreaterThanOrEqualTo(10);
        mockMvc.perform(get("/actuator/health")).andExpect(status().isOk());
    }
}
