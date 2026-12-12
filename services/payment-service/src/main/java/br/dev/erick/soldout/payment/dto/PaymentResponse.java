package br.dev.erick.soldout.payment.dto;

import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.PaymentStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** What the payment screen polls: the status, and for Pix the code to copy or draw as a QR (RF13). */
public record PaymentResponse(
        UUID paymentId,
        UUID orderId,
        PaymentStatus status,
        PaymentMethod method,
        BigDecimal amount,
        String chargeId,
        String pixCopyPaste,
        Instant expiresAt,
        Instant approvedAt) {

    public static PaymentResponse of(Payment payment) {
        return new PaymentResponse(
                payment.getId(),
                payment.getOrderId(),
                payment.getStatus(),
                payment.getMethod(),
                payment.getAmount(),
                payment.getPspChargeId(),
                payment.getPixCopyPaste(),
                payment.getExpiresAt(),
                payment.getApprovedAt());
    }
}
