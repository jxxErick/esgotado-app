package br.dev.erick.soldout.psp.service;

import static br.dev.erick.soldout.psp.PspFixtures.API_KEY;
import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.psp.MutableClock;
import br.dev.erick.soldout.psp.PspFixtures;
import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.random.RandomGenerator;
import org.junit.jupiter.api.Test;

class CardProcessingServiceTest {

    private final MutableClock clock = new MutableClock(NOW);
    private final ChargeRepository charges = new ChargeRepository();
    private final WebhookService webhooks = mock(WebhookService.class);
    private final PspProperties properties = PspFixtures.properties(0.3, 12);
    private final ChargeService chargeService = new ChargeService(charges, webhooks, properties, clock);

    private CardProcessingService processing(double draw) {
        return new CardProcessingService(charges, webhooks, fixed(draw), properties, clock);
    }

    private ChargeResponse cardCharge() {
        return chargeService.create(
                API_KEY,
                "key-1",
                new CreateChargeRequest("order-1", new BigDecimal("396.00"), ChargeMethod.CARD, null));
    }

    @Test
    void waitsTheProcessingDelayBeforeAnswering() {
        ChargeResponse charge = cardCharge();
        clock.advance(Duration.ofMillis(999));

        processing(0.9).answerDue();

        assertThat(chargeService.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.PENDING);
        verifyNoInteractions(webhooks);
    }

    @Test
    void approvesWhenTheDrawIsAboveTheDeclineRate() {
        ChargeResponse charge = cardCharge();
        clock.advance(Duration.ofSeconds(1));

        processing(0.3).answerDue();

        assertThat(chargeService.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.PAID);
        verify(webhooks).notify(any(), eq(WebhookType.PAID));
    }

    @Test
    void declinesWhenTheDrawIsBelowTheDeclineRate() {
        ChargeResponse charge = cardCharge();
        clock.advance(Duration.ofSeconds(1));

        processing(0.29).answerDue();

        assertThat(chargeService.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.DECLINED);
        verify(webhooks).notify(any(), eq(WebhookType.DECLINED));
    }

    private static RandomGenerator fixed(double draw) {
        return new RandomGenerator() {
            @Override
            public long nextLong() {
                return 0;
            }

            @Override
            public double nextDouble() {
                return draw;
            }
        };
    }
}
