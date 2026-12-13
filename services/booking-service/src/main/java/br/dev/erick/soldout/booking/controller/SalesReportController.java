package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.dto.SalesReportResponse;
import br.dev.erick.soldout.booking.service.SalesReportService;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The organizer's sales panel of one event; the screen asks again whenever the live map moves (RF27). */
@RestController
@RequestMapping("/events/{eventId}/sales")
public class SalesReportController {

    private final SalesReportService salesReportService;

    public SalesReportController(SalesReportService salesReportService) {
        this.salesReportService = salesReportService;
    }

    @GetMapping
    public SalesReportResponse report(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID eventId) {
        return salesReportService.report(eventId, UUID.fromString(jwt.getSubject()));
    }
}
