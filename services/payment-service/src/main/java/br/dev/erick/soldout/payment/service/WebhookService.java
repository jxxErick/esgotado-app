package br.dev.erick.soldout.payment.service;

import br.dev.erick.soldout.payment.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.payment.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.payment.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.payment.dto.PspWebhookPayload;
import br.dev.erick.soldout.payment.exception.BusinessRuleException;
import br.dev.erick.soldout.payment.exception.InvalidWebhookException;
import br.dev.erick.soldout.payment.model.ChargeEvent;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.RefundRepository;
import br.dev.erick.soldout.payment.repository.WebhookReceiptRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * Applies the bank's webhooks (T3.4). Only a signed and fresh one gets in, each event applies once however many times
 * it comes (RF19), and the payment's state machine ignores what arrives late or out of order. A paid charge always
 * wins: even after the payment was cancelled or expired the money is in, so it is approved, and booking decides
 * between tickets and a refund (docs/02-design.md §7.2).
 */
@Service
public class WebhookService {

    private static final Logger log = LoggerFactory.getLogger(WebhookService.class);

    private static final String CARD_DECLINED = "CARD_DECLINED";

    private final WebhookVerifier verifier;
    private final WebhookReceiptRepository receipts;
    private final PaymentRepository payments;
    private final RefundRepository refunds;
    private final MessagePublisher publisher;
    private final JsonMapper jsonMapper;
    private final Clock clock;

    public WebhookService(
            WebhookVerifier verifier,
            WebhookReceiptRepository receipts,
            PaymentRepository payments,
            RefundRepository refunds,
            MessagePublisher publisher,
            JsonMapper jsonMapper,
            Clock clock) {
        this.verifier = verifier;
        this.receipts = receipts;
        this.payments = payments;
        this.refunds = refunds;
        this.publisher = publisher;
        this.jsonMapper = jsonMapper;
        this.clock = clock;
    }

    @Transactional
    public void receive(ReceivedWebhook webhook) {
        verifier.verify(webhook);
        PspWebhookPayload event = read(webhook.body());
        // The header is not signed; only the event id inside the signed body counts
        if (!event.eventId().toString().equals(webhook.eventId())) {
            throw new InvalidWebhookException("X-Psp-Event-Id does not match the signed body");
        }
        Instant now = clock.instant();
        if (receipts.markReceived(event.eventId(), event.chargeId(), event.type(), now) == 0) {
            log.debug("Webhook {} was already applied", event.eventId());
            return;
        }
        Optional<ChargeEvent> type = ChargeEvent.of(event.type());
        Optional<Payment> payment = orderId(event.reference()).flatMap(payments::findLockedByOrderId);
        if (type.isEmpty() || payment.isEmpty()) {
            log.warn(
                    "Webhook {} ({} for {}) is nothing this service knows",
                    event.eventId(),
                    event.type(),
                    event.reference());
            return;
        }
        if (!apply(type.get(), payment.get(), event, now)) {
            log.info(
                    "Webhook {} ({}) changes nothing: payment {} is {}",
                    event.eventId(),
                    event.type(),
                    payment.get().getId(),
                    payment.get().getStatus());
        }
    }

    private boolean apply(ChargeEvent type, Payment payment, PspWebhookPayload event, Instant now) {
        return switch (type) {
            case PAID -> approve(payment, event.chargeId(), now);
            case DECLINED -> decline(payment, now);
            case REFUNDED -> refund(payment, now);
            case CANCELLED -> payment.cancel(now);
            case EXPIRED -> payment.expire(now);
        };
    }

    private boolean approve(Payment payment, String chargeId, Instant now) {
        if (!payment.approve(chargeId, now)) {
            return false;
        }
        publisher.publish(
                PaymentApprovedMessage.TOPIC,
                payment.getOrderId().toString(),
                new PaymentApprovedMessage(payment.getOrderId(), payment.getId(), payment.getAmount(), now));
        return true;
    }

    private boolean decline(Payment payment, Instant now) {
        if (!payment.decline(now)) {
            return false;
        }
        publisher.publish(
                PaymentDeclinedMessage.TOPIC,
                payment.getOrderId().toString(),
                new PaymentDeclinedMessage(payment.getOrderId(), payment.getId(), CARD_DECLINED));
        return true;
    }

    private boolean refund(Payment payment, Instant now) {
        if (!payment.markRefunded(now)) {
            return false;
        }
        refunds.findLockedByPaymentId(payment.getId()).ifPresent(refund -> refund.complete(now));
        publisher.publish(
                PaymentRefundedMessage.TOPIC,
                payment.getOrderId().toString(),
                new PaymentRefundedMessage(payment.getOrderId(), payment.getId(), payment.getAmount(), now));
        return true;
    }

    private PspWebhookPayload read(String body) {
        try {
            PspWebhookPayload event = jsonMapper.readValue(body, PspWebhookPayload.class);
            if (event.eventId() == null || event.type() == null || event.chargeId() == null) {
                throw new BusinessRuleException("O webhook não tem eventId, type ou chargeId.");
            }
            return event;
        } catch (JacksonException unreadable) {
            throw new BusinessRuleException("O corpo do webhook não é um JSON válido.");
        }
    }

    private static Optional<UUID> orderId(String reference) {
        if (reference == null) {
            return Optional.empty();
        }
        try {
            return Optional.of(UUID.fromString(reference));
        } catch (IllegalArgumentException notOurs) {
            return Optional.empty();
        }
    }
}
