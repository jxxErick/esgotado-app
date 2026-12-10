package br.dev.erick.soldout.gateway;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.InetSocketAddress;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.reactive.server.WebTestClient;

/** Every service is played by one tiny HTTP server that answers with the method and path it received. */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT)
class GatewayRoutingTest {

    private static final HttpServer ECHO_SERVICE = startEchoService();

    @Value("${local.server.port}")
    private int port;

    private WebTestClient client;

    @DynamicPropertySource
    static void pointEveryRouteAtTheEchoService(DynamicPropertyRegistry registry) {
        String echo = "http://localhost:" + ECHO_SERVICE.getAddress().getPort();
        registry.add("soldout.gateway.catalog-uri", () -> echo);
        registry.add("soldout.gateway.payment-uri", () -> echo);
        registry.add("soldout.gateway.psp-uri", () -> echo);
        registry.add("spring.cloud.discovery.client.simple.instances.booking-service[0].uri", () -> echo);
        registry.add("spring.cloud.discovery.client.simple.instances.booking-service[1].uri", () -> echo);
    }

    @AfterAll
    static void stopEchoService() {
        ECHO_SERVICE.stop(0);
    }

    @BeforeEach
    void connect() {
        client =
                WebTestClient.bindToServer().baseUrl("http://localhost:" + port).build();
    }

    @Test
    void stripsTheCatalogPrefixAndKeepsTheQuery() {
        assertThat(call(HttpMethod.GET, "/api/catalog/events?q=rock")).isEqualTo("GET /events?q=rock");
    }

    @Test
    void sendsBookingThroughTheLoadBalancer() {
        assertThat(call(HttpMethod.POST, "/api/booking/holds")).isEqualTo("POST /holds");
    }

    @Test
    void exposesOnlyThePaymentStatus() {
        assertThat(call(HttpMethod.GET, "/api/payments/orders/42")).isEqualTo("GET /orders/42");
        assertNotRouted(HttpMethod.POST, "/api/payments/webhooks/psp");
    }

    @Test
    void exposesOnlyTheBankAppAndChaosRoutes() {
        assertThat(call(HttpMethod.GET, "/api/psp/charges/ch_1")).isEqualTo("GET /charges/ch_1");
        assertThat(call(HttpMethod.POST, "/api/psp/charges/ch_1/pay")).isEqualTo("POST /charges/ch_1/pay");
        assertThat(call(HttpMethod.PUT, "/api/psp/chaos")).isEqualTo("PUT /chaos");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges/ch_1/cancel");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges/ch_1/refunds");
    }

    @Test
    void knowsNothingOutsideApi() {
        assertNotRouted(HttpMethod.GET, "/actuator/env");
        assertNotRouted(HttpMethod.GET, "/api/unknown/thing");
    }

    private String call(HttpMethod method, String uri) {
        return client.method(method)
                .uri(uri)
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .returnResult()
                .getResponseBody();
    }

    private void assertNotRouted(HttpMethod method, String uri) {
        client.method(method).uri(uri).exchange().expectStatus().isEqualTo(HttpStatus.NOT_FOUND);
    }

    private static HttpServer startEchoService() {
        try {
            HttpServer server = HttpServer.create(new InetSocketAddress("localhost", 0), 0);
            server.createContext("/", exchange -> {
                byte[] body = (exchange.getRequestMethod() + " " + exchange.getRequestURI()).getBytes(UTF_8);
                exchange.sendResponseHeaders(200, body.length);
                exchange.getResponseBody().write(body);
                exchange.close();
            });
            server.start();
            return server;
        } catch (IOException exception) {
            throw new UncheckedIOException(exception);
        }
    }
}
