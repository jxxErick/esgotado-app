package br.dev.erick.soldout.catalog.controller;

import br.dev.erick.soldout.catalog.dto.CreateVenueRequest;
import br.dev.erick.soldout.catalog.dto.VenueResponse;
import br.dev.erick.soldout.catalog.service.VenueService;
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
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The organizer's venues (role checked in SecurityConfig, owner checked in the service). */
@RestController
@RequestMapping("/venues")
public class VenueController {

    private final VenueService venueService;

    public VenueController(VenueService venueService) {
        this.venueService = venueService;
    }

    @PostMapping
    public ResponseEntity<VenueResponse> create(
            @AuthenticationPrincipal Jwt user, @Valid @RequestBody CreateVenueRequest request) {
        VenueResponse venue = venueService.create(userId(user), request);
        return ResponseEntity.created(URI.create("/venues/" + venue.id())).body(venue);
    }

    @GetMapping
    public List<VenueResponse> listMine(@AuthenticationPrincipal Jwt user) {
        return venueService.listMine(userId(user));
    }

    @GetMapping("/{venueId}")
    public VenueResponse find(@AuthenticationPrincipal Jwt user, @PathVariable UUID venueId) {
        return venueService.find(userId(user), venueId);
    }

    private static UUID userId(Jwt user) {
        return UUID.fromString(user.getSubject());
    }
}
