package br.dev.erick.soldout.psp.dto;

import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** A charge as the merchant and the "bank's app" see it; pixCopyPaste and expiresAt are null for cards. */
public record ChargeResponse(
        UUID chargeId,
        String reference,
        ChargeMethod method,
        BigDecimal amount,
        ChargeStatus status,
        String pixCopyPaste,
        String merchantName,
        Instant createdAt,
        Instant expiresAt,
        Instant paidAt) {

    public static ChargeResponse of(Charge charge, String merchantName) {
        return new ChargeResponse(
                charge.getId(),
                charge.getReference(),
                charge.getMethod(),
                charge.getAmount(),
                charge.getStatus(),
                charge.getPixCopyPaste(),
                merchantName,
                charge.getCreatedAt(),
                charge.getExpiresAt(),
                charge.getPaidAt());
    }
}
