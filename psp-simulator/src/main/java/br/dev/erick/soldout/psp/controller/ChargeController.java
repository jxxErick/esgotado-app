package br.dev.erick.soldout.psp.controller;

import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.dto.RefundResponse;
import br.dev.erick.soldout.psp.service.ChargeService;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Charges (docs/02-design.md §8). Creating, cancelling and refunding take the merchant's X-Api-Key and stay on the
 * internal network; reading and paying are what the "bank's app" uses through the gateway.
 */
@RestController
@RequestMapping("/charges")
public class ChargeController {

    private static final String API_KEY = "X-Api-Key";
    private static final String IDEMPOTENCY_KEY = "Idempotency-Key";

    private final ChargeService charges;

    public ChargeController(ChargeService charges) {
        this.charges = charges;
    }

    @PostMapping
    public ResponseEntity<ChargeResponse> create(
            @RequestHeader(API_KEY) String apiKey,
            @RequestHeader(IDEMPOTENCY_KEY) String idempotencyKey,
            @Valid @RequestBody CreateChargeRequest request) {
        ChargeResponse charge = charges.create(apiKey, idempotencyKey, request);
        return ResponseEntity.created(URI.create("/charges/" + charge.chargeId()))
                .body(charge);
    }

    @GetMapping("/{chargeId}")
    public ChargeResponse get(@PathVariable UUID chargeId) {
        return charges.get(chargeId);
    }

    @PostMapping("/{chargeId}/pay")
    public ChargeResponse pay(@PathVariable UUID chargeId) {
        return charges.pay(chargeId);
    }

    @PostMapping("/{chargeId}/cancel")
    public ChargeResponse cancel(@RequestHeader(API_KEY) String apiKey, @PathVariable UUID chargeId) {
        return charges.cancel(apiKey, chargeId);
    }

    @PostMapping("/{chargeId}/refunds")
    public ResponseEntity<RefundResponse> refund(
            @RequestHeader(API_KEY) String apiKey,
            @RequestHeader(IDEMPOTENCY_KEY) String idempotencyKey,
            @PathVariable UUID chargeId) {
        return ResponseEntity.status(HttpStatus.CREATED).body(charges.refund(apiKey, chargeId, idempotencyKey));
    }
}
