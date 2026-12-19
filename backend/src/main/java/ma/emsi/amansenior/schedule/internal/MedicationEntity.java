package ma.emsi.amansenior.schedule.internal;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import ma.emsi.amansenior.shared.SensitiveStringConverter;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "medications")
class MedicationEntity {

    @Id
    private UUID id;

    @Column(name = "senior_id", nullable = false)
    private UUID seniorId;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "name_enc", nullable = false)
    private String name;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "dosage_note_enc")
    private String dosageNote;

    @Convert(converter = SensitiveStringConverter.class)
    @Column(name = "optional_note_enc")
    private String optionalNote;

    @Column(name = "form_icon_key", nullable = false, length = 24)
    private String formIconKey = "TABLET_ROUND";

    @Column(name = "frequency_type", nullable = false, length = 20)
    private String frequencyType = "DAILY";

    @Column(name = "days_of_week", length = 32)
    private String daysOfWeek;

    @Column(name = "interval_hours")
    private Short intervalHours;

    @Column(name = "times_of_day_json", nullable = false)
    private String timesOfDayJson;

    @Column(name = "start_date", nullable = false)
    private LocalDate startDate;

    @Column(name = "end_date")
    private LocalDate endDate;

    @Column(name = "grace_minutes", nullable = false)
    private short graceMinutes = 60;

    @Column(name = "snooze_minutes", nullable = false)
    private short snoozeMinutes = 10;

    @Column(name = "ringtone_key", nullable = false, length = 32)
    private String ringtoneKey = "classic_bell";

    @Column(name = "notify_caregivers_on_missed", nullable = false)
    private boolean notifyCaregiversOnMissed = true;

    @Column(nullable = false)
    private boolean active = true;

    @Column(name = "last_modified_by_caregiver", nullable = false)
    private boolean lastModifiedByCaregiver;

    @Column(nullable = false)
    private long version = 1;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

    @Column(name = "updated_by", nullable = false)
    private UUID updatedBy;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected MedicationEntity() {}

    UUID getId() { return id; }
    void setId(UUID id) { this.id = id; }
    UUID getSeniorId() { return seniorId; }
    void setSeniorId(UUID seniorId) { this.seniorId = seniorId; }
    String getName() { return name; }
    void setName(String name) { this.name = name; }
    String getDosageNote() { return dosageNote; }
    void setDosageNote(String dosageNote) { this.dosageNote = dosageNote; }
    String getOptionalNote() { return optionalNote; }
    void setOptionalNote(String optionalNote) { this.optionalNote = optionalNote; }
    String getFormIconKey() { return formIconKey; }
    void setFormIconKey(String formIconKey) { this.formIconKey = formIconKey; }
    String getFrequencyType() { return frequencyType; }
    void setFrequencyType(String frequencyType) { this.frequencyType = frequencyType; }
    String getDaysOfWeek() { return daysOfWeek; }
    void setDaysOfWeek(String daysOfWeek) { this.daysOfWeek = daysOfWeek; }
    Short getIntervalHours() { return intervalHours; }
    void setIntervalHours(Short intervalHours) { this.intervalHours = intervalHours; }
    String getTimesOfDayJson() { return timesOfDayJson; }
    void setTimesOfDayJson(String timesOfDayJson) { this.timesOfDayJson = timesOfDayJson; }
    LocalDate getStartDate() { return startDate; }
    void setStartDate(LocalDate startDate) { this.startDate = startDate; }
    LocalDate getEndDate() { return endDate; }
    void setEndDate(LocalDate endDate) { this.endDate = endDate; }
    short getGraceMinutes() { return graceMinutes; }
    void setGraceMinutes(short graceMinutes) { this.graceMinutes = graceMinutes; }
    short getSnoozeMinutes() { return snoozeMinutes; }
    void setSnoozeMinutes(short snoozeMinutes) { this.snoozeMinutes = snoozeMinutes; }
    String getRingtoneKey() { return ringtoneKey; }
    void setRingtoneKey(String ringtoneKey) { this.ringtoneKey = ringtoneKey; }
    boolean isNotifyCaregiversOnMissed() { return notifyCaregiversOnMissed; }
    void setNotifyCaregiversOnMissed(boolean v) { this.notifyCaregiversOnMissed = v; }
    boolean isActive() { return active; }
    void setActive(boolean active) { this.active = active; }
    boolean isLastModifiedByCaregiver() { return lastModifiedByCaregiver; }
    void setLastModifiedByCaregiver(boolean v) { this.lastModifiedByCaregiver = v; }
    long getVersion() { return version; }
    void setVersion(long version) { this.version = version; }
    UUID getCreatedBy() { return createdBy; }
    void setCreatedBy(UUID createdBy) { this.createdBy = createdBy; }
    UUID getUpdatedBy() { return updatedBy; }
    void setUpdatedBy(UUID updatedBy) { this.updatedBy = updatedBy; }
    Instant getCreatedAt() { return createdAt; }
    void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    Instant getUpdatedAt() { return updatedAt; }
    void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
