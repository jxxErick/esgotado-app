package br.dev.erick.soldout.psp.service;

import br.dev.erick.soldout.psp.exception.BankUnavailableException;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.repository.ChaosSettingsRepository;
import java.time.Duration;
import java.util.random.RandomGenerator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * The bank's chaos mode (RF28, RNF04). An admin turns it on through the gateway and the bank misbehaves the way real
 * ones do: slow and failing merchant calls, webhooks that come twice or late, declined cards. That is how payment's
 * timeouts, retries, circuit breaker and idempotency get tested on the running stack.
 */
@Service
public class ChaosService {

    private static final Logger log = LoggerFactory.getLogger(ChaosService.class);

    private final ChaosSettingsRepository settings;
    private final RandomGenerator random;

    public ChaosService(ChaosSettingsRepository settings, RandomGenerator chaosRandom) {
        this.settings = settings;
        this.random = chaosRandom;
    }

    public ChaosSettings current() {
        return settings.get();
    }

    public ChaosSettings change(ChaosSettings next) {
        settings.save(next);
        if (next.isActive()) {
            log.warn("Chaos mode on: {}", next);
        } else {
            log.info("Chaos mode off");
        }
        return next;
    }

    /**
     * Runs before each merchant call: waits the latency, then fails the configured share of calls. A call that waits
     * past the merchant's timeout still goes through, as in a real bank; the Idempotency-Key is what makes the
     * merchant's retry safe.
     */
    public void disturbMerchantCall() {
        ChaosSettings now = settings.get();
        pause(now.latency());
        if (draw(now.errorRate())) {
            throw new BankUnavailableException("O banco está instável. Tente de novo em instantes.");
        }
    }

    public boolean declinesCard() {
        return draw(settings.get().cardDeclineRate());
    }

    /** True for about that share of the calls; a share of zero never draws. */
    private boolean draw(double share) {
        return share > 0 && random.nextDouble() < share;
    }

    private static void pause(Duration latency) {
        if (latency.isZero()) {
            return;
        }
        try {
            Thread.sleep(latency);
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        }
    }
}
