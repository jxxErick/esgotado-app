package br.dev.erick.soldout.psp.config;

import java.net.http.HttpClient;
import java.util.Random;
import java.util.random.RandomGenerator;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

/** The webhook calls give up after the configured timeout, so a slow merchant cannot hold the delivery job. */
@Configuration
public class WebhookClientConfig {

    @Bean
    RestClient webhookRestClient(PspProperties properties) {
        HttpClient httpClient = HttpClient.newBuilder()
                .connectTimeout(properties.webhookTimeout())
                .build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
        requestFactory.setReadTimeout(properties.webhookTimeout());
        return RestClient.builder().requestFactory(requestFactory).build();
    }

    /** Decides which card charges get declined; java.util.Random is safe to share between threads. */
    @Bean
    RandomGenerator cardDecisionRandom() {
        return new Random();
    }
}
