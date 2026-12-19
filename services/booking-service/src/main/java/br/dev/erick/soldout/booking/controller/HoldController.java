package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.dto.CreateHoldRequest;
import br.dev.erick.soldout.booking.dto.HoldResponse;
import br.dev.erick.soldout.booking.service.HoldService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.net.URI;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Holding seats, seeing the hold and letting it go (RF09, RF10). */
@RestController
@RequestMapping("/holds")
public class HoldController {

    private final HoldService holdService;

    public HoldController(HoldService holdService) {
        this.holdService = holdService;
    }

    /**
     * Same Idempotency-Key, same answer: the hold created the first time. An event with a waiting room also asks for
     * the pass in X-Queue-Pass (RF26).
     */
    @PostMapping
    public ResponseEntity<HoldResponse> hold(
            @AuthenticationPrincipal Jwt jwt,
            @RequestHeader("Idempotency-Key") @NotBlank @Size(max = 100) String idempotencyKey,
            @RequestHeader(value = "X-Queue-Pass", required = false) @Size(max = 500) String queuePass,
            @Valid @RequestBody CreateHoldRequest request) {
        HoldResponse hold = holdService.hold(userId(jwt), idempotencyKey, request, queuePass);
        return ResponseEntity.created(URI.create("/holds/" + hold.holdId())).body(hold);
    }

    /** With ?coupon=, each seat comes priced with the coupon the buyer typed; asking takes none of its uses. */
    @GetMapping("/{holdId}")
    public HoldResponse get(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID holdId,
            @RequestParam(required = false) @Size(max = 40) String coupon) {
        return holdService.get(holdId, userId(jwt), coupon);
    }

    @DeleteMapping("/{holdId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void release(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID holdId) {
        holdService.release(holdId, userId(jwt));
    }

    private static UUID userId(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
