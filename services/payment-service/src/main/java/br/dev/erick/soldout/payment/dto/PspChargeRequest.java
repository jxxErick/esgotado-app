package br.dev.erick.soldout.payment.dto;

import br.dev.erick.soldout.payment.model.PaymentMethod;
import java.math.BigDecimal;
import java.time.Instant;

/** POST /charges at the bank; expiresAt only for Pix. */
public record PspChargeRequest(String reference, BigDecimal amount, PaymentMethod method, Instant expiresAt) {}
