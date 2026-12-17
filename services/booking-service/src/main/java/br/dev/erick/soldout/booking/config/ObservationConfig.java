package br.dev.erick.soldout.booking.config;

import io.micrometer.observation.ObservationPredicate;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.server.observation.ServerRequestObservationContext;

/** What stays out of the traces and metrics (docs/02-design.md §12). */
@Configuration
public class ObservationConfig {

    /** The gateway checks the health of each instance every few seconds; those checks would bury the requests. */
    @Bean
    public ObservationPredicate noActuatorObservations() {
        return (name, context) -> !(context instanceof ServerRequestObservationContext request
                && request.getCarrier().getRequestURI().startsWith("/actuator"));
    }
}
