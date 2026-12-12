package br.dev.erick.soldout.payment.model;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A charge to ask the bank for. The payment id is the Idempotency-Key, so asking again after a timeout gives back the
 * same charge; the reference (the order id) comes back in every webhook.
 */
public record ChargeOrder(
        UUID paymentId, String reference, BigDecimal amount, PaymentMethod method, Instant expiresAt) {}
