package ma.emsi.amansenior.wellbeing.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "daily_checkins")
class DailyCheckinEntity {
    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Column(name = "local_date", nullable = false)
    private LocalDate localDate;

    @Column(name = "confirmed_at", nullable = false)
    private Instant confirmedAt;

    @Column(length = 16)
    private String mood;

    @Column(nullable = false, length = 16)
    private String source = "BUTTON";

    protected DailyCheckinEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    LocalDate getLocalDate() { return localDate; }
    void setLocalDate(LocalDate d) { this.localDate = d; }
    Instant getConfirmedAt() { return confirmedAt; }
    void setConfirmedAt(Instant t) { this.confirmedAt = t; }
    String getMood() { return mood; }
    void setMood(String m) { this.mood = m; }
    String getSource() { return source; }
    void setSource(String s) { this.source = s; }
}
