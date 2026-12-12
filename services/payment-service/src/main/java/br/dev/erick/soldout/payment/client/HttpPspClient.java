package br.dev.erick.soldout.payment.client;

import br.dev.erick.soldout.payment.dto.PspChargeRequest;
import br.dev.erick.soldout.payment.dto.PspChargeResponse;
import br.dev.erick.soldout.payment.dto.PspRefundResponse;
import br.dev.erick.soldout.payment.exception.PspRejectedException;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.RefundOrder;
import br.dev.erick.soldout.payment.model.RefundReceipt;
import io.github.resilience4j.circuitbreaker.CallNotPermittedException;
import io.github.resilience4j.circuitbreaker.CircuitBreaker;
import io.github.resilience4j.retry.Retry;
import java.util.function.Supplier;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClientException;

/**
 * The bank over HTTP, with the three guards of RNF04: the timeouts of the RestClient, a few quick retries, and a
 * circuit breaker that stops calling a bank that keeps failing. Each retry goes through the breaker, so it counts
 * every failure, and an open breaker is never retried.
 */
@Component
public class HttpPspClient implements PspClient {

    private static final String CHARGE_ALREADY_PAID = "charge-already-paid";

    private final PspApiClient api;
    private final CircuitBreaker circuitBreaker;
    private final Retry retry;

    public HttpPspClient(PspApiClient api, CircuitBreaker pspCircuitBreaker, Retry pspRetry) {
        this.api = api;
        this.circuitBreaker = pspCircuitBreaker;
        this.retry = pspRetry;
    }

    @Override
    public CreatedCharge createCharge(ChargeOrder order) {
        PspChargeResponse charge = call(
                "create charge",
                () -> api.create(
                        order.paymentId().toString(),
                        new PspChargeRequest(order.reference(), order.amount(), order.method(), order.expiresAt())));
        return new CreatedCharge(charge.chargeId(), charge.pixCopyPaste());
    }

    @Override
    public CancelOutcome cancelCharge(String chargeId) {
        return call("cancel charge", () -> {
            try {
                PspChargeResponse charge = api.cancel(chargeId);
                return "CANCELLED".equals(charge.status()) ? CancelOutcome.CANCELLED : CancelOutcome.ALREADY_CLOSED;
            } catch (HttpClientErrorException.Conflict conflict) {
                if (conflict.getResponseBodyAsString().contains(CHARGE_ALREADY_PAID)) {
                    return CancelOutcome.ALREADY_PAID;
                }
                throw conflict;
            }
        });
    }

    @Override
    public RefundReceipt refund(RefundOrder order) {
        PspRefundResponse refund = call(
                "refund", () -> api.refund(order.chargeId(), order.refundId().toString()));
        return new RefundReceipt(refund.refundId());
    }

    private <T> T call(String operation, Supplier<T> request) {
        Supplier<T> guarded = CircuitBreaker.decorateSupplier(circuitBreaker, () -> translated(operation, request));
        try {
            return Retry.decorateSupplier(retry, guarded).get();
        } catch (CallNotPermittedException open) {
            throw new PspUnavailableException("The bank's circuit is open; " + operation + " not attempted", open);
        }
    }

    /** A 4xx is the bank's answer and stays one; anything else (5xx, timeout, refused connection) may pass. */
    private static <T> T translated(String operation, Supplier<T> request) {
        try {
            return request.get();
        } catch (HttpClientErrorException.TooManyRequests busy) {
            throw new PspUnavailableException(operation + ": the bank asked to slow down", busy);
        } catch (HttpClientErrorException refused) {
            throw new PspRejectedException(
                    refused.getStatusCode().value(),
                    operation + " refused by the bank: " + refused.getStatusText(),
                    refused);
        } catch (RestClientException failure) {
            // 5xx, timeouts, refused connections: the bank may answer on the next try
            throw new PspUnavailableException(operation + " failed: " + failure.getMessage(), failure);
        }
    }
}
