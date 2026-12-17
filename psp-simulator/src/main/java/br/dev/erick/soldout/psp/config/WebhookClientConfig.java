package br.dev.erick.soldout.psp.config;

import io.micrometer.observation.ObservationRegistry;
import java.net.http.HttpClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

/** The webhook calls give up after the configured timeout, so a slow merchant cannot hold the delivery job. */
@Configuration
public class WebhookClientConfig {

    @Bean
    RestClient webhookRestClient(PspProperties properties, ObservationRegistry observationRegistry) {
        HttpClient httpClient = HttpClient.newBuilder()
                .connectTimeout(properties.webhookTimeout())
                .build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
        requestFactory.setReadTimeout(properties.webhookTimeout());
        // Each webhook is a span, and its traceparent goes to the merchant (docs/02-design.md §12)
        return RestClient.builder()
                .requestFactory(requestFactory)
                .observationRegistry(observationRegistry)
                .build();
    }
}
