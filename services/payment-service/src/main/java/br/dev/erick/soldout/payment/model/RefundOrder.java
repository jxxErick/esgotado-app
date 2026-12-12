package br.dev.erick.soldout.payment.model;

import java.util.UUID;

/** A refund to ask the bank for; the refund id is the Idempotency-Key. */
public record RefundOrder(UUID refundId, String chargeId) {}
