package br.dev.erick.soldout.psp.model;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** The full refund of a paid charge; the merchant's Idempotency-Key makes a repeated request return this one. */
public record ChargeRefund(UUID id, String idempotencyKey, BigDecimal amount, Instant refundedAt) {}
