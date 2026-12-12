package br.dev.erick.soldout.psp.service;

import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.time.Clock;
import java.time.Instant;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/** A Pix charge nobody paid in time closes on its own, and the merchant hears about it. */
@Service
public class ChargeExpirationService {

    private final ChargeRepository charges;
    private final WebhookService webhooks;
    private final Clock clock;

    public ChargeExpirationService(ChargeRepository charges, WebhookService webhooks, Clock clock) {
        this.charges = charges;
        this.webhooks = webhooks;
        this.clock = clock;
    }

    @Scheduled(fixedDelayString = "${soldout.psp.job-interval}")
    public void expireDue() {
        Instant now = clock.instant();
        charges.findPending(ChargeMethod.PIX).stream()
                .filter(charge -> charge.expire(now))
                .forEach(charge -> webhooks.notify(charge, WebhookType.EXPIRED));
    }
}
