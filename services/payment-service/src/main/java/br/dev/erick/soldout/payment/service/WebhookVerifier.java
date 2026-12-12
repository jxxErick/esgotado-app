package br.dev.erick.soldout.payment.service;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.payment.config.PaymentProperties;
import br.dev.erick.soldout.payment.config.PspProperties;
import br.dev.erick.soldout.payment.exception.InvalidWebhookException;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Clock;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.stereotype.Component;

/**
 * Lets in only a webhook the bank signed, and only while it is fresh (docs/02-design.md §9): the HMAC-SHA256 of
 * timestamp + "." + body under the shared secret, compared in constant time, and a timestamp a few minutes from now
 * at most, so a webhook caught on the way cannot be played again later.
 */
@Component
public class WebhookVerifier {

    private static final String ALGORITHM = "HmacSHA256";
    private static final String PREFIX = "sha256=";

    private final SecretKeySpec key;
    private final long toleranceSeconds;
    private final Clock clock;

    public WebhookVerifier(PspProperties psp, PaymentProperties properties, Clock clock) {
        this.key = new SecretKeySpec(psp.webhookSecret().getBytes(UTF_8), ALGORITHM);
        this.toleranceSeconds = properties.webhookTolerance().toSeconds();
        this.clock = clock;
    }

    public void verify(ReceivedWebhook webhook) {
        long sentAt = epochSeconds(webhook.timestamp());
        long now = clock.instant().getEpochSecond();
        if (sentAt < now - toleranceSeconds || sentAt > now + toleranceSeconds) {
            throw new InvalidWebhookException("The timestamp is too far from now: " + webhook.timestamp());
        }
        String expected = PREFIX + HexFormat.of().formatHex(hmac(webhook.timestamp() + "." + webhook.body()));
        if (!MessageDigest.isEqual(expected.getBytes(UTF_8), webhook.signature().getBytes(UTF_8))) {
            throw new InvalidWebhookException("The signature does not match the body");
        }
    }

    private static long epochSeconds(String timestamp) {
        try {
            return Long.parseLong(timestamp);
        } catch (NumberFormatException notANumber) {
            throw new InvalidWebhookException("The timestamp is not a number: " + timestamp);
        }
    }

    private byte[] hmac(String signed) {
        try {
            Mac mac = Mac.getInstance(ALGORITHM);
            mac.init(key);
            return mac.doFinal(signed.getBytes(UTF_8));
        } catch (GeneralSecurityException unavailable) {
            throw new IllegalStateException("HmacSHA256 is not available in this JVM", unavailable);
        }
    }
}
