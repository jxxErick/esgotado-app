package br.dev.erick.soldout.payment.model;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.payment.config.PaymentProperties;
import br.dev.erick.soldout.payment.config.PspProperties;
import java.math.BigDecimal;
import java.net.URI;
import java.security.GeneralSecurityException;
import java.time.Duration;
import java.time.Instant;
import java.util.HexFormat;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/** One order paid in the tests, and the bank's webhooks about it, signed as the bank signs them. */
public final class PaymentFixtures {

    public static final Instant NOW = Instant.parse("2026-12-12T15:00:00Z");
    public static final UUID ORDER_ID = UUID.fromString("0e6f3c1a-5d1b-4c38-9a59-7d2f8f1c2b10");
    public static final UUID CUSTOMER_ID = UUID.fromString("5b2d7c0e-8f4a-4e1d-b6a3-2c9e1f0d4a77");
    public static final UUID EVENT_ID = UUID.fromString("9a1c4e7f-3b2d-4f6a-8e5c-1d0b2a3c4e5f");
    public static final BigDecimal AMOUNT = new BigDecimal("297.00");
    public static final Instant EXPIRES_AT = NOW.plus(Duration.ofMinutes(10));
    public static final String CHARGE_ID = "ch_4f1c2b10";
    public static final String PIX_CODE = "00020101021226580014br.gov.bcb.pix0136pix.esgotado.dev/qr/v2/4f1c2b10";
    public static final String API_KEY = "test-api-key";
    public static final String WEBHOOK_SECRET = "test-webhook-secret";

    private PaymentFixtures() {}

    public static Payment pendingPayment(PaymentMethod method) {
        return Payment.register(ORDER_ID, CUSTOMER_ID, AMOUNT, method, EXPIRES_AT, NOW, NOW.plusSeconds(30));
    }

    public static Payment awaitingPix() {
        Payment payment = pendingPayment(PaymentMethod.PIX);
        payment.recordCharge(new CreatedCharge(CHARGE_ID, PIX_CODE), NOW);
        return payment;
    }

    public static Payment approvedPix() {
        Payment payment = awaitingPix();
        payment.approve(CHARGE_ID, NOW.plusSeconds(60));
        return payment;
    }

    public static PaymentProperties paymentProperties() {
        return new PaymentProperties(
                Duration.ofSeconds(1),
                20,
                Duration.ofSeconds(30),
                Duration.ofSeconds(2),
                Duration.ofSeconds(60),
                Duration.ofMinutes(5));
    }

    public static PspProperties pspProperties() {
        return new PspProperties(
                URI.create("http://localhost:8084"),
                API_KEY,
                WEBHOOK_SECRET,
                Duration.ofSeconds(1),
                Duration.ofSeconds(1),
                3,
                Duration.ofMillis(10),
                50,
                4,
                4,
                Duration.ofMinutes(1));
    }

    /** The body the bank sends, field by field as in docs/02-design.md §8. */
    public static String webhookBody(UUID eventId, String type, String chargeId, UUID orderId) {
        return """
                {"eventId":"%s","type":"%s","chargeId":"%s","reference":"%s","amount":297.00,\
                "occurredAt":"2026-12-12T15:01:00Z"}""".formatted(eventId, type, chargeId, orderId);
    }

    /** A webhook signed with the shared secret at the given moment, as the bank would deliver it. */
    public static ReceivedWebhook signedWebhook(UUID eventId, String body, Instant sentAt) {
        String timestamp = Long.toString(sentAt.getEpochSecond());
        return new ReceivedWebhook(eventId.toString(), timestamp, signature(WEBHOOK_SECRET, timestamp, body), body);
    }

    public static String signature(String secret, String timestamp, String body) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(UTF_8), "HmacSHA256"));
            return "sha256=" + HexFormat.of().formatHex(mac.doFinal((timestamp + "." + body).getBytes(UTF_8)));
        } catch (GeneralSecurityException unavailable) {
            throw new IllegalStateException(unavailable);
        }
    }
}
