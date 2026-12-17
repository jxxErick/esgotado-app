package br.dev.erick.soldout.psp.config;

import br.dev.erick.soldout.psp.repository.ChaosSettingsRepository;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.binder.MeterBinder;
import java.util.Random;
import java.util.random.RandomGenerator;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** The bank's luck: which cards get declined and which calls fail in chaos mode. */
@Configuration
public class ChaosConfig {

    /** java.util.Random is safe to share between threads. */
    @Bean
    RandomGenerator chaosRandom() {
        return new Random();
    }

    /** 1 while the chaos mode is on: the dashboard shows when the bank was disturbed (docs/02-design.md §12). */
    @Bean
    MeterBinder chaosMetrics(ChaosSettingsRepository settings) {
        return registry -> Gauge.builder(
                        "soldout.bank.chaos",
                        settings,
                        repository -> repository.get().isActive() ? 1 : 0)
                .description("1 while the bank's chaos mode is on")
                .register(registry);
    }
}
