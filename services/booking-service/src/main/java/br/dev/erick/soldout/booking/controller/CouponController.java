package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.dto.CouponResponse;
import br.dev.erick.soldout.booking.dto.CreateCouponRequest;
import br.dev.erick.soldout.booking.service.CouponService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The discount coupons of one event, created and followed by its organizer. */
@RestController
@RequestMapping("/events/{eventId}/coupons")
public class CouponController {

    private final CouponService couponService;

    public CouponController(CouponService couponService) {
        this.couponService = couponService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public CouponResponse create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID eventId,
            @Valid @RequestBody CreateCouponRequest request) {
        return couponService.create(eventId, userId(jwt), request);
    }

    @GetMapping
    public List<CouponResponse> list(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID eventId) {
        return couponService.list(eventId, userId(jwt));
    }

    private static UUID userId(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
