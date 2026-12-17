package br.dev.erick.soldout.gateway.config;

import io.micrometer.observation.ObservationPredicate;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.server.reactive.observation.ServerRequestObservationContext;
import org.springframework.web.reactive.function.client.ClientRequestObservationContext;

/** What stays out of the traces and metrics (docs/02-design.md §12). */
@Configuration
public class ObservationConfig {

    /**
     * The load balancer checks the health of each instance every few seconds, and those checks are the gateway's only
     * WebClient calls: the requests it routes have an observation of their own.
     */
    @Bean
    public ObservationPredicate noHealthCheckObservations() {
        return (name, context) -> !(context instanceof ClientRequestObservationContext
                || context instanceof ServerRequestObservationContext request
                        && request.getCarrier().getPath().value().startsWith("/actuator"));
    }
}
