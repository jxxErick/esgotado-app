package br.dev.erick.soldout.gateway;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.test.context.DynamicPropertyRegistrar;

/** One echo service per route, and two for booking, shared by every test that runs on the same context. */
@TestConfiguration(proxyBeanMethods = false)
class UpstreamsTestConfiguration {

    static final EchoService CATALOG = EchoService.start("catalog");
    static final EchoService BOOKING_1 = EchoService.start("booking-1");
    static final EchoService BOOKING_2 = EchoService.start("booking-2");
    static final EchoService PAYMENT = EchoService.start("payment");
    static final EchoService PSP = EchoService.start("psp");

    @Bean
    DynamicPropertyRegistrar upstreams() {
        return registry -> {
            registry.add("soldout.gateway.catalog-uri", CATALOG::uri);
            registry.add("soldout.gateway.payment-uri", PAYMENT::uri);
            registry.add("soldout.gateway.psp-uri", PSP::uri);
            registry.add("spring.cloud.discovery.client.simple.instances.booking-service[0].uri", BOOKING_1::uri);
            registry.add("spring.cloud.discovery.client.simple.instances.booking-service[1].uri", BOOKING_2::uri);
        };
    }
}
