package ma.emsi.amansenior.schedule.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
class ScheduleController {

    private final ScheduleService scheduleService;

    ScheduleController(ScheduleService scheduleService) {
        this.scheduleService = scheduleService;
    }

    @GetMapping("/seniors/{seniorId}/medications")
    List<ScheduleService.MedicationDto> listMedications(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        return scheduleService.listMedications(actor, seniorId);
    }

    @PostMapping("/seniors/{seniorId}/medications")
    @ResponseStatus(HttpStatus.CREATED)
    ScheduleService.MedicationDto createMedication(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestBody ScheduleService.CreateMedicationRequest request
    ) {
        return scheduleService.createMedication(actor, seniorId, request);
    }

    @PutMapping("/medications/{medicationId}")
    ScheduleService.MedicationDto updateMedication(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID medicationId,
            @RequestBody ScheduleService.UpdateMedicationRequest request
    ) {
        return scheduleService.updateMedication(actor, medicationId, request);
    }

    @DeleteMapping("/medications/{medicationId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteMedication(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID medicationId
    ) {
        scheduleService.deactivateMedication(actor, medicationId);
    }

    @GetMapping("/medications/{medicationId}/revisions")
    List<ScheduleService.EntityRevisionDto> listMedicationRevisions(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID medicationId
    ) {
        return scheduleService.listMedicationRevisions(actor, medicationId);
    }

    @GetMapping("/seniors/{seniorId}/doses")
    List<ScheduleService.DoseEventDto> listDoses(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to,
            @RequestParam(required = false) String status
    ) {
        return scheduleService.listDoses(actor, seniorId, from, to, status);
    }

    @PostMapping("/doses/taken")
    ScheduleService.DoseEventDto markTaken(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestBody ScheduleService.DoseActionRequest request
    ) {
        return scheduleService.markDoseTaken(actor, request);
    }

    @PostMapping("/doses/snooze")
    ScheduleService.DoseEventDto snooze(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @RequestBody ScheduleService.DoseActionRequest request
    ) {
        return scheduleService.snoozeDose(actor, request);
    }

    @GetMapping("/seniors/{seniorId}/appointments")
    List<ScheduleService.AppointmentDto> listAppointments(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId
    ) {
        return scheduleService.listAppointments(actor, seniorId);
    }

    @PostMapping("/seniors/{seniorId}/appointments")
    @ResponseStatus(HttpStatus.CREATED)
    ScheduleService.AppointmentDto createAppointment(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestBody ScheduleService.CreateAppointmentRequest request
    ) {
        return scheduleService.createAppointment(actor, seniorId, request);
    }

    @PutMapping("/appointments/{appointmentId}")
    ScheduleService.AppointmentDto updateAppointment(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID appointmentId,
            @RequestBody ScheduleService.UpdateAppointmentRequest request
    ) {
        return scheduleService.updateAppointment(actor, appointmentId, request);
    }

    @DeleteMapping("/appointments/{appointmentId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteAppointment(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID appointmentId
    ) {
        scheduleService.cancelAppointment(actor, appointmentId);
    }

    @GetMapping("/appointments/{appointmentId}/revisions")
    List<ScheduleService.EntityRevisionDto> listAppointmentRevisions(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID appointmentId
    ) {
        return scheduleService.listAppointmentRevisions(actor, appointmentId);
    }

    @GetMapping("/seniors/{seniorId}/sync")
    Map<String, Object> sync(
            @AuthenticationPrincipal AuthenticatedPrincipal actor,
            @PathVariable UUID seniorId,
            @RequestParam(required = false) Instant since
    ) {
        return scheduleService.syncSeniorSchedule(actor, seniorId, since);
    }
}
