package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.dto.CheckInEventResponse;
import br.dev.erick.soldout.booking.dto.CheckInRequest;
import br.dev.erick.soldout.booking.dto.CheckInResponse;
import br.dev.erick.soldout.booking.service.CheckInService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The gate (RF22, RF23): the shows it can work and the reading of each QR. */
@RestController
@RequestMapping("/check-ins")
public class CheckInController {

    private final CheckInService checkIns;

    public CheckInController(CheckInService checkIns) {
        this.checkIns = checkIns;
    }

    /** VALID, ALREADY_USED and INVALID are all answers to a read, so each one comes back as 200. */
    @PostMapping
    public CheckInResponse checkIn(@Valid @RequestBody CheckInRequest request) {
        return checkIns.checkIn(request);
    }

    @GetMapping("/events")
    public List<CheckInEventResponse> events() {
        return checkIns.events();
    }
}
