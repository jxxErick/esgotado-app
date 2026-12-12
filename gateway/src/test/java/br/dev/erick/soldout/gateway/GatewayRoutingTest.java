package br.dev.erick.soldout.gateway;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.test.web.reactive.server.WebTestClient;
import reactor.core.Disposable;

/** Every route lands on its service without the /api/&lt;service&gt; prefix; nothing outside the list gets through. */
@GatewayTest
class GatewayRoutingTest {

    @Value("${local.server.port}")
    private int port;

    private WebTestClient client;

    @BeforeEach
    void connect() {
        client =
                WebTestClient.bindToServer().baseUrl("http://localhost:" + port).build();
    }

    @Test
    void stripsTheCatalogPrefixAndKeepsTheQuery() {
        client.get()
                .uri("/api/catalog/events?q=rock")
                .exchange()
                .expectStatus()
                .isOk()
                .expectHeader()
                .valueEquals(EchoService.SERVICE_HEADER, "catalog")
                .expectBody(String.class)
                .isEqualTo("GET /events?q=rock");
    }

    @Test
    void sendsBookingThroughTheLoadBalancer() {
        client.post()
                .uri("/api/booking/holds")
                .headers(bearer(Tokens.customer()))
                .exchange()
                .expectStatus()
                .isOk()
                .expectHeader()
                .value(EchoService.SERVICE_HEADER, name -> assertThat(name).isIn("booking-1", "booking-2"))
                .expectBody(String.class)
                .isEqualTo("POST /holds");
    }

    @Test
    void handsTheTokenOnSoTheServiceChecksItAgain() {
        String token = Tokens.customer();
        client.get()
                .uri("/api/booking/orders")
                .headers(bearer(token))
                .exchange()
                .expectStatus()
                .isOk()
                .expectHeader()
                .valueEquals(EchoService.AUTHORIZATION_HEADER, "Bearer " + token);
    }

    @Test
    void exposesOnlyThePaymentStatus() {
        client.get()
                .uri("/api/payments/orders/42")
                .headers(bearer(Tokens.customer()))
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .isEqualTo("GET /orders/42");
        assertNotRouted(HttpMethod.POST, "/api/payments/webhooks/psp");
    }

    @Test
    void exposesOnlyTheBankAppAndChaosRoutes() {
        client.get()
                .uri("/api/psp/charges/ch_1")
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .isEqualTo("GET /charges/ch_1");
        client.post()
                .uri("/api/psp/charges/ch_1/pay")
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .isEqualTo("POST /charges/ch_1/pay");
        client.put()
                .uri("/api/psp/chaos")
                .headers(bearer(Tokens.admin()))
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .isEqualTo("PUT /chaos");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges/ch_1/cancel");
        assertNotRouted(HttpMethod.POST, "/api/psp/charges/ch_1/refunds");
    }

    @Test
    void knowsNothingElseUnderApi() {
        assertNotRouted(HttpMethod.GET, "/api/unknown/thing");
    }

    @Test
    void streamsServerSentEventsAsTheyComeWithoutBuffering() throws InterruptedException {
        CountDownLatch gate = new CountDownLatch(1);
        UpstreamsTestConfiguration.BOOKING_1.holdStreamsUntil(gate);
        UpstreamsTestConfiguration.BOOKING_2.holdStreamsUntil(gate);
        BlockingQueue<String> received = new LinkedBlockingQueue<>();
        Disposable stream = client.get()
                .uri("/api/booking/events/e1/seats/stream")
                .accept(MediaType.TEXT_EVENT_STREAM)
                .exchange()
                .expectStatus()
                .isOk()
                .returnResult(String.class)
                .getResponseBody()
                .subscribe(received::add);
        try {
            // The service still holds the second event: the first is only here if nobody buffered it
            assertThat(received.poll(3, TimeUnit.SECONDS)).isEqualTo("first");
            gate.countDown();
            assertThat(received.poll(3, TimeUnit.SECONDS)).isEqualTo("second");
        } finally {
            gate.countDown();
            stream.dispose();
        }
    }

    /** Not even an admin token gets further: the route does not exist. */
    private void assertNotRouted(HttpMethod method, String uri) {
        client.method(method)
                .uri(uri)
                .headers(bearer(Tokens.admin()))
                .exchange()
                .expectStatus()
                .isNotFound()
                .expectHeader()
                .contentType(MediaType.APPLICATION_PROBLEM_JSON)
                .expectHeader()
                .doesNotExist(EchoService.SERVICE_HEADER)
                .expectBody()
                .jsonPath("$.type")
                .isEqualTo("urn:soldout:problem:not-found")
                .jsonPath("$.title")
                .isEqualTo("Não encontrado");
    }

    static Consumer<HttpHeaders> bearer(String token) {
        return headers -> headers.setBearerAuth(token);
    }
}
