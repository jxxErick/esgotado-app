package br.dev.erick.soldout.psp.service;

import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.random.RandomGenerator;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/** The bank answers a card charge by itself after a short pause, declining the configured share of them (RF14). */
@Service
public class CardProcessingService {

    private final ChargeRepository charges;
    private final WebhookService webhooks;
    private final RandomGenerator random;
    private final PspProperties properties;
    private final Clock clock;

    public CardProcessingService(
            ChargeRepository charges,
            WebhookService webhooks,
            RandomGenerator cardDecisionRandom,
            PspProperties properties,
            Clock clock) {
        this.charges = charges;
        this.webhooks = webhooks;
        this.random = cardDecisionRandom;
        this.properties = properties;
        this.clock = clock;
    }

    @Scheduled(fixedDelayString = "${soldout.psp.job-interval}")
    public void answerDue() {
        Instant now = clock.instant();
        Instant createdBefore = now.minus(properties.cardProcessingDelay());
        charges.findPending(ChargeMethod.CARD).stream()
                .filter(charge -> !charge.getCreatedAt().isAfter(createdBefore))
                .forEach(charge -> answer(charge, now));
    }

    private void answer(Charge charge, Instant now) {
        if (random.nextDouble() < properties.cardDeclineRate()) {
            if (charge.decline(now)) {
                webhooks.notify(charge, WebhookType.DECLINED);
            }
        } else if (charge.approve(now)) {
            webhooks.notify(charge, WebhookType.PAID);
        }
    }
}
