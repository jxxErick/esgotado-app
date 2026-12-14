package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.WAITING_ROOM;
import static org.assertj.core.api.Assertions.assertThatNoException;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.booking.config.WaitingRoomProperties;
import br.dev.erick.soldout.booking.exception.QueuePassException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

class QueuePassServiceTest {

    private static final Instant EXPIRES = NOW.plus(Duration.ofMinutes(15));
    private static final String INVALID = "Esse passe da fila não vale aqui. Entre na sala de espera deste evento.";

    private final QueuePassService passes = new QueuePassService(WAITING_ROOM);

    @Test
    void letsTheCustomerItWasIssuedToHoldUntilItRunsOut() {
        String pass = passes.issue(EVENT_ID, CUSTOMER, EXPIRES);

        assertThatNoException().isThrownBy(() -> passes.check(pass, EVENT_ID, CUSTOMER, NOW));
        assertThatNoException().isThrownBy(() -> passes.check(pass, EVENT_ID, CUSTOMER, EXPIRES.minusMillis(1)));
    }

    @Test
    void aPassThatRanOutSendsTheCustomerBackToTheLine() {
        String pass = passes.issue(EVENT_ID, CUSTOMER, EXPIRES);

        assertThatThrownBy(() -> passes.check(pass, EVENT_ID, CUSTOMER, EXPIRES))
                .isInstanceOf(QueuePassException.class)
                .hasMessage("Seu passe da fila venceu. Entre na sala de espera de novo.");
    }

    @Test
    void aPassOnlyWorksForItsEventAndItsCustomer() {
        String pass = passes.issue(EVENT_ID, CUSTOMER, EXPIRES);

        assertThatThrownBy(() -> passes.check(pass, UUID.randomUUID(), CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
        assertThatThrownBy(() -> passes.check(pass, EVENT_ID, OTHER_CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
    }

    @Test
    void refusesAPassChangedAfterSigning() {
        String pass = passes.issue(EVENT_ID, CUSTOMER, EXPIRES);
        String signature = pass.substring(pass.indexOf('.') + 1);
        String anotherCustomer = claims(EVENT_ID + ":" + OTHER_CUSTOMER + ":" + EXPIRES.toEpochMilli());
        String longer = claims(EVENT_ID + ":" + CUSTOMER + ":"
                + EXPIRES.plus(Duration.ofDays(1)).toEpochMilli());

        assertThatThrownBy(() -> passes.check(anotherCustomer + "." + signature, EVENT_ID, OTHER_CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
        assertThatThrownBy(() -> passes.check(longer + "." + signature, EVENT_ID, CUSTOMER, EXPIRES))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
    }

    @Test
    void refusesAPassSignedWithAnotherKey() {
        QueuePassService elsewhere = new QueuePassService(new WaitingRoomProperties(
                "another-queue-pass-secret-of-32-characters", Duration.ofMinutes(15), Duration.ofSeconds(1)));
        String pass = elsewhere.issue(EVENT_ID, CUSTOMER, EXPIRES);

        assertThatThrownBy(() -> passes.check(pass, EVENT_ID, CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
    }

    @ParameterizedTest
    @ValueSource(strings = {"no-dot-here", "not base64!.at all?", ".", "a.b.c", "ZXZlbnQ.c2lnbmF0dXJl"})
    void refusesWhatIsNotAPass(String garbage) {
        assertThatThrownBy(() -> passes.check(garbage, EVENT_ID, CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessage(INVALID);
    }

    @Test
    void withoutAPassItSaysThereIsALine() {
        assertThatThrownBy(() -> passes.check(null, EVENT_ID, CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessageStartingWith("Este evento tem fila virtual");
        assertThatThrownBy(() -> passes.check("  ", EVENT_ID, CUSTOMER, NOW))
                .isInstanceOf(QueuePassException.class)
                .hasMessageStartingWith("Este evento tem fila virtual");
    }

    private static String claims(String text) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(text.getBytes(StandardCharsets.UTF_8));
    }
}
