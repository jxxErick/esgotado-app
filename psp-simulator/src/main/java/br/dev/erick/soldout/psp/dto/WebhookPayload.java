package br.dev.erick.soldout.psp.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * The body of a webhook. The type is charge.paid, charge.declined, charge.cancelled, charge.expired or
 * charge.refunded; the reference is the merchant's own id for the charge.
 */
public record WebhookPayload(
        UUID eventId, String type, UUID chargeId, String reference, BigDecimal amount, Instant occurredAt) {}
