package br.dev.erick.soldout.catalog.controller;

import br.dev.erick.soldout.catalog.dto.CreateEventRequest;
import br.dev.erick.soldout.catalog.dto.OrganizerEventResponse;
import br.dev.erick.soldout.catalog.dto.SetPricesRequest;
import br.dev.erick.soldout.catalog.service.EventService;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Drafts, prices and publication of the organizer's events. */
@RestController
@RequestMapping("/events")
public class OrganizerEventController {

    private final EventService eventService;

    public OrganizerEventController(EventService eventService) {
        this.eventService = eventService;
    }

    @PostMapping
    public ResponseEntity<OrganizerEventResponse> createDraft(
            @AuthenticationPrincipal Jwt user, @Valid @RequestBody CreateEventRequest request) {
        OrganizerEventResponse event = eventService.createDraft(userId(user), request);
        return ResponseEntity.created(URI.create("/events/" + event.id())).body(event);
    }

    @GetMapping("/mine")
    public List<OrganizerEventResponse> listMine(@AuthenticationPrincipal Jwt user) {
        return eventService.listMine(userId(user));
    }

    @PutMapping("/{eventId}/prices")
    public OrganizerEventResponse replacePrices(
            @AuthenticationPrincipal Jwt user,
            @PathVariable UUID eventId,
            @Valid @RequestBody SetPricesRequest request) {
        return eventService.replacePrices(userId(user), eventId, request);
    }

    @PostMapping("/{eventId}/publish")
    public OrganizerEventResponse publish(@AuthenticationPrincipal Jwt user, @PathVariable UUID eventId) {
        return eventService.publish(userId(user), eventId);
    }

    private static UUID userId(Jwt user) {
        return UUID.fromString(user.getSubject());
    }
}
