package br.dev.erick.soldout.psp.config;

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
}
