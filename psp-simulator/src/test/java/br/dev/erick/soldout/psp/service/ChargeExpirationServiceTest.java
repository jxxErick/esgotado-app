package br.dev.erick.soldout.psp.service;

import static br.dev.erick.soldout.psp.PspFixtures.API_KEY;
import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.psp.MutableClock;
import br.dev.erick.soldout.psp.PspFixtures;
import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.math.BigDecimal;
import java.time.Duration;
import org.junit.jupiter.api.Test;

class ChargeExpirationServiceTest {

    private final MutableClock clock = new MutableClock(NOW);
    private final ChargeRepository charges = new ChargeRepository();
    private final WebhookService webhooks = mock(WebhookService.class);
    private final ChargeService chargeService = new ChargeService(
            charges, webhooks, PspFixtures.calm(), PspFixtures.noTraces(), PspFixtures.properties(), clock);
    private final ChargeExpirationService expiration = new ChargeExpirationService(charges, webhooks, clock);

    @Test
    void closesAnUnpaidPixChargeAtItsDueTimeAndTellsTheMerchantOnce() {
        ChargeResponse charge = chargeService.create(
                API_KEY, "key-1", new CreateChargeRequest("order-1", new BigDecimal("396.00"), ChargeMethod.PIX, null));

        clock.advance(Duration.ofMinutes(15).minusSeconds(1));
        expiration.expireDue();
        verifyNoInteractions(webhooks);

        clock.advance(Duration.ofSeconds(1));
        expiration.expireDue();
        expiration.expireDue();

        assertThat(chargeService.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.EXPIRED);
        verify(webhooks, times(1)).notify(any(), eq(WebhookType.EXPIRED));
    }
}
