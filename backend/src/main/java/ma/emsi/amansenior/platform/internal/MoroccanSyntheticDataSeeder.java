package ma.emsi.amansenior.platform.internal;

import ma.emsi.amansenior.schedule.ScheduleFacade;
import ma.emsi.amansenior.shared.SensitiveStringConverter;
import ma.emsi.amansenior.shared.TimeProvider;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;

/**
 * Seeds fictional Moroccan personas (RG-8) automatically in dev/demo/local profiles when DB is empty.
 */
@Component
@Profile({"dev", "demo", "local"})
class MoroccanSyntheticDataSeeder implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(MoroccanSyntheticDataSeeder.class);

    static final UUID SENIOR_AHMED = UUID.fromString("01950000-0000-7000-8000-000000000001");
    static final UUID SENIOR_FATIMA = UUID.fromString("01950000-0000-7000-8000-000000000002");
    static final UUID CG_YOUSSEF = UUID.fromString("01950000-0000-7000-8000-000000000011");
    static final UUID CG_KHADIJA = UUID.fromString("01950000-0000-7000-8000-000000000012");
    static final UUID ADMIN_TECH = UUID.fromString("01950000-0000-7000-8000-000000000099");

    private final JdbcTemplate jdbcTemplate;
    private final PasswordEncoder passwordEncoder;
    private final SensitiveStringConverter converter;
    private final ScheduleFacade scheduleFacade;
    private final TimeProvider timeProvider;

    MoroccanSyntheticDataSeeder(
            JdbcTemplate jdbcTemplate,
            PasswordEncoder passwordEncoder,
            SensitiveStringConverter converter,
            ScheduleFacade scheduleFacade,
            TimeProvider timeProvider
    ) {
        this.jdbcTemplate = jdbcTemplate;
        this.passwordEncoder = passwordEncoder;
        this.converter = converter;
        this.scheduleFacade = scheduleFacade;
        this.timeProvider = timeProvider;
    }

    @Override
    public void run(ApplicationArguments args) {
        Integer count = jdbcTemplate.queryForObject("SELECT COUNT(*) FROM users", Integer.class);
        if (count != null && count > 0) {
            return;
        }
        Instant now = timeProvider.now();
        Timestamp ts = Timestamp.from(now);
        String pin1234 = passwordEncoder.encode("1234");
        String pin5678 = passwordEncoder.encode("5678");
        String passDemo = passwordEncoder.encode("DemoPass123!");
        String passAdmin = passwordEncoder.encode("AdminPass123!");

        String userSql = """
                INSERT INTO users (id, role, full_name, phone, email, email_verified, secret_hash, birth_year,
                    relationship_label, preferred_locale, font_scale, theme_mode, timezone,
                    disclaimer_accepted_at, cndp_consent_accepted_at, status, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'LIGHT', 'Africa/Casablanca', ?, ?, 'ACTIVE', ?, ?)
                """;
        jdbcTemplate.update(userSql, SENIOR_AHMED, "SENIOR", "Hajj Ahmed Bennani", "+212600000001", null, true, pin1234, 1948, null, "ar_MA", 1.25, ts, ts, ts, ts);
        jdbcTemplate.update(userSql, SENIOR_FATIMA, "SENIOR", "Lalla Fatima Alaoui", "+212600000002", null, true, pin5678, 1951, null, "fr", 1.15, ts, ts, ts, ts);
        jdbcTemplate.update(userSql, CG_YOUSSEF, "PROCHE", "Youssef Bennani", "+212600000011", "youssef.demo@amansenior.ma", true, passDemo, null, "Fils", "fr", 1.00, ts, ts, ts, ts);
        jdbcTemplate.update(userSql, CG_KHADIJA, "PROCHE", "Khadija Bennani", "+212600000012", "khadija.demo@amansenior.ma", true, passDemo, null, "Fille", "fr", 1.00, ts, ts, ts, ts);
        jdbcTemplate.update(userSql, ADMIN_TECH, "ADMIN", "Admin Technique", null, "admin.demo@amansenior.ma", true, passAdmin, null, null, "fr", 1.00, ts, ts, ts, ts);

        String linkSql = """
                INSERT INTO care_links (id, senior_id, caregiver_id, status,
                    can_view_checkins, can_view_medications, can_view_appointments, can_edit_reminders,
                    receives_absence_alerts, receives_missed_dose_alerts, receives_help_requests,
                    escalation_rank, created_at, activated_at, updated_at)
                VALUES (?, ?, ?, 'ACTIF', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """;
        // Youssef: full permissions on Hajj Ahmed (Rank 1) & Lalla Fatima (Rank 1)
        jdbcTemplate.update(linkSql, UUID.randomUUID(), SENIOR_AHMED, CG_YOUSSEF, true, true, true, true, true, true, true, 1, ts, ts, ts);
        jdbcTemplate.update(linkSql, UUID.randomUUID(), SENIOR_FATIMA, CG_YOUSSEF, true, true, true, false, true, true, true, 1, ts, ts, ts);
        // Khadija: checkins & absence only, medications MASKED (RF-5.4 zero-leak proof!)
        jdbcTemplate.update(linkSql, UUID.randomUUID(), SENIOR_AHMED, CG_KHADIJA, true, false, false, false, true, false, true, 2, ts, ts, ts);

        LocalDate today = now.atZone(ZoneId.of("Africa/Casablanca")).toLocalDate();
        UUID med1 = UUID.fromString("01950000-0000-7000-8000-000000000101");
        UUID med2 = UUID.fromString("01950000-0000-7000-8000-000000000102");
        String medSql = """
                INSERT INTO medications (id, senior_id, name_enc, dosage_note_enc, optional_note_enc, form_icon_key,
                    frequency_type, times_of_day_json, start_date, grace_minutes, snooze_minutes,
                    ringtone_key, notify_caregivers_on_missed, active, last_modified_by_caregiver,
                    version, created_by, updated_by, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, 'DAILY', ?, ?, 60, 10, 'classic_bell', true, true, false, 1, ?, ?, ?, ?)
                """;
        jdbcTemplate.update(medSql, med1, SENIOR_AHMED, converter.convertToDatabaseColumn("Simvastatine"),
                converter.convertToDatabaseColumn("5 mg — Après le repas"),
                converter.convertToDatabaseColumn("Prendre avec un grand verre d'eau après le repas. Éviter le jus de pamplemousse."),
                "TABLET_ROUND",
                "[\"08:00\",\"20:00\"]", today.minusDays(1), SENIOR_AHMED, SENIOR_AHMED, ts, ts);
        jdbcTemplate.update(medSql, med2, SENIOR_AHMED, converter.convertToDatabaseColumn("Salbutamol Inhalateur"),
                converter.convertToDatabaseColumn("2 bouffées si besoin"),
                converter.convertToDatabaseColumn("Bien agiter avant chaque inhalation, puis rincer la bouche à l'eau claire."),
                "INHALER",
                "[\"12:00\"]", today.minusDays(1), SENIOR_AHMED, SENIOR_AHMED, ts, ts);
        scheduleFacade.materializeWindow(med1, today, 7);
        scheduleFacade.materializeWindow(med2, today, 7);

        jdbcTemplate.update("""
                INSERT INTO appointments (id, senior_id, scheduled_at, location_enc, motif_enc,
                    remind_offsets_json, status, last_modified_by_caregiver, version, created_by, updated_by, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, '[1440,120]', 'PLANIFIE', true, 1, ?, ?, ?, ?)
                """, UUID.randomUUID(), SENIOR_AHMED, Timestamp.from(now.plus(Duration.ofDays(3))),
                converter.convertToDatabaseColumn("CHU Ibn Rochd — Casablanca"),
                converter.convertToDatabaseColumn("Contrôle cardiologie annuel"), CG_YOUSSEF, CG_YOUSSEF, ts, ts);

        log.info("Seeded synthetic Moroccan demo family (RG-8): Hajj Ahmed (+212600000001 / 1234), Lalla Fatima, Youssef, Khadija, Admin");
    }
}
