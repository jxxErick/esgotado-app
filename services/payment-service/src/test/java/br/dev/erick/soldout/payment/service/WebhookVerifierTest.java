package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.pspProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.signature;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.signedWebhook;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.webhookBody;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.exception.InvalidWebhookException;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class WebhookVerifierTest {

    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final String BODY = webhookBody(EVENT_ID, "charge.paid", CHARGE_ID, ORDER_ID);

    private final MutableClock clock = new MutableClock(NOW);
    private final WebhookVerifier verifier = new WebhookVerifier(pspProperties(), paymentProperties(), clock);

    @Test
    void letsInAWebhookSignedWithTheSharedSecret() {
        assertThatCode(() -> verifier.verify(signedWebhook(EVENT_ID, BODY, NOW)))
                .doesNotThrowAnyException();
    }

    @Test
    void acceptsTimestampsUpToTheToleranceEitherWay() {
        assertThatCode(() -> verifier.verify(signedWebhook(EVENT_ID, BODY, NOW.minus(Duration.ofMinutes(5)))))
                .doesNotThrowAnyException();
        assertThatCode(() -> verifier.verify(signedWebhook(EVENT_ID, BODY, NOW.plus(Duration.ofMinutes(5)))))
                .doesNotThrowAnyException();
    }

    @Test
    void refusesABodyChangedOnTheWay() {
        ReceivedWebhook signed = signedWebhook(EVENT_ID, BODY, NOW);
        ReceivedWebhook tampered = new ReceivedWebhook(
                signed.eventId(), signed.timestamp(), signed.signature(), BODY.replace("297.00", "2.97"));

        assertThatThrownBy(() -> verifier.verify(tampered))
                .isInstanceOf(InvalidWebhookException.class)
                .hasMessage("The signature does not match the body");
    }

    @Test
    void refusesASignatureMadeWithAnotherSecret() {
        String timestamp = Long.toString(NOW.getEpochSecond());
        ReceivedWebhook forged =
                new ReceivedWebhook(EVENT_ID.toString(), timestamp, signature("guessed", timestamp, BODY), BODY);

        assertThatThrownBy(() -> verifier.verify(forged)).isInstanceOf(InvalidWebhookException.class);
    }

    @Test
    void refusesAnOldWebhookPlayedAgain() {
        ReceivedWebhook captured = signedWebhook(EVENT_ID, BODY, NOW);
        clock.advance(Duration.ofMinutes(5).plusSeconds(1));

        assertThatThrownBy(() -> verifier.verify(captured))
                .isInstanceOf(InvalidWebhookException.class)
                .hasMessageStartingWith("The timestamp is too far from now");
    }

    @Test
    void refusesATimestampFromTheFutureOrNotANumber() {
        ReceivedWebhook future = signedWebhook(EVENT_ID, BODY, NOW.plus(Duration.ofMinutes(6)));
        ReceivedWebhook garbled = new ReceivedWebhook(EVENT_ID.toString(), "yesterday", "sha256=00", BODY);

        assertThatThrownBy(() -> verifier.verify(future)).isInstanceOf(InvalidWebhookException.class);
        assertThatThrownBy(() -> verifier.verify(garbled))
                .isInstanceOf(InvalidWebhookException.class)
                .hasMessage("The timestamp is not a number: yesterday");
    }
}
