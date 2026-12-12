package br.dev.erick.soldout.payment.client;

import br.dev.erick.soldout.payment.dto.PspChargeRequest;
import br.dev.erick.soldout.payment.dto.PspChargeResponse;
import br.dev.erick.soldout.payment.dto.PspRefundResponse;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.service.annotation.HttpExchange;
import org.springframework.web.service.annotation.PostExchange;

/** The bank's HTTP API (docs/02-design.md §8); the X-Api-Key goes on every call from PspClientConfig. */
@HttpExchange("/charges")
public interface PspApiClient {

    @PostExchange
    PspChargeResponse create(
            @RequestHeader("Idempotency-Key") String idempotencyKey, @RequestBody PspChargeRequest request);

    @PostExchange("/{chargeId}/cancel")
    PspChargeResponse cancel(@PathVariable String chargeId);

    @PostExchange("/{chargeId}/refunds")
    PspRefundResponse refund(@PathVariable String chargeId, @RequestHeader("Idempotency-Key") String idempotencyKey);
}
