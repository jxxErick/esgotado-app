package br.dev.erick.soldout.payment.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** The body of the bank's webhook; the reference is the order id this service gave the charge. */
public record PspWebhookPayload(
        UUID eventId, String type, String chargeId, String reference, BigDecimal amount, Instant occurredAt) {}
