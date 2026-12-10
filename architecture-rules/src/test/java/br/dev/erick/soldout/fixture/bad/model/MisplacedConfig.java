package br.dev.erick.soldout.fixture.bad.model;

import java.time.Clock;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class MisplacedConfig {

    @Bean
    Clock clock() {
        return Clock.systemUTC();
    }
}
