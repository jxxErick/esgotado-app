package br.dev.erick.soldout.payment.config;

import br.dev.erick.soldout.payment.client.PspApiClient;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import io.github.resilience4j.circuitbreaker.CircuitBreaker;
import io.github.resilience4j.circuitbreaker.CircuitBreakerConfig;
import io.github.resilience4j.core.IntervalFunction;
import io.github.resilience4j.retry.Retry;
import io.github.resilience4j.retry.RetryConfig;
import io.micrometer.observation.ObservationRegistry;
import java.net.http.HttpClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.support.RestClientAdapter;
import org.springframework.web.service.invoker.HttpServiceProxyFactory;

/** The bank's client: explicit timeouts, the merchant key on every call, and the retry and circuit breaker (RNF04). */
@Configuration
public class PspClientConfig {

    private static final Logger log = LoggerFactory.getLogger(PspClientConfig.class);

    @Bean
    public PspApiClient pspApiClient(PspProperties properties, ObservationRegistry observationRegistry) {
        HttpClient httpClient = HttpClient.newBuilder()
                .connectTimeout(properties.connectTimeout())
                .build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
        requestFactory.setReadTimeout(properties.readTimeout());
        RestClient restClient = RestClient.builder()
                .baseUrl(properties.url().toString())
                .requestFactory(requestFactory)
                .defaultHeader("X-Api-Key", properties.apiKey())
                // Each call is a span, and its traceparent goes to the bank (docs/02-design.md §12)
                .observationRegistry(observationRegistry)
                .build();
        return HttpServiceProxyFactory.builderFor(RestClientAdapter.create(restClient))
                .build()
                .createClient(PspApiClient.class);
    }

    /** Opens when too many of the latest calls fail; only an unavailable bank counts, never a refusal. */
    @Bean
    public CircuitBreaker pspCircuitBreaker(PspProperties properties) {
        CircuitBreaker circuitBreaker = CircuitBreaker.of(
                "psp",
                CircuitBreakerConfig.custom()
                        .slidingWindowType(CircuitBreakerConfig.SlidingWindowType.COUNT_BASED)
                        .slidingWindowSize(properties.slidingWindow())
                        .minimumNumberOfCalls(properties.minimumCalls())
                        .failureRateThreshold(properties.failureRateThreshold())
                        .waitDurationInOpenState(properties.openDuration())
                        .permittedNumberOfCallsInHalfOpenState(2)
                        .recordExceptions(PspUnavailableException.class)
                        .build());
        circuitBreaker
                .getEventPublisher()
                .onStateTransition(event -> log.warn("Bank circuit: {}", event.getStateTransition()));
        return circuitBreaker;
    }

    @Bean
    public Retry pspRetry(PspProperties properties) {
        return Retry.of(
                "psp",
                RetryConfig.custom()
                        .maxAttempts(properties.retryAttempts())
                        .intervalFunction(IntervalFunction.ofExponentialBackoff(properties.retryWait(), 2.0))
                        .retryExceptions(PspUnavailableException.class)
                        .build());
    }
}
