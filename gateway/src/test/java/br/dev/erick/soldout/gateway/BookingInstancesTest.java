package br.dev.erick.soldout.gateway;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.URI;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.cloud.client.ServiceInstance;
import org.springframework.cloud.client.loadbalancer.Response;
import org.springframework.cloud.client.loadbalancer.reactive.ReactiveLoadBalancer;
import org.springframework.cloud.loadbalancer.support.LoadBalancerClientFactory;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpMethod;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.reactive.server.WebTestClient;
import reactor.core.publisher.Mono;

/**
 * Booking on more than one instance (RNF05): the load balancer takes turns between the live ones, its health check
 * leaves a dead one out, and a refused connection goes to the other instance. The next health check is an hour away
 * here, so an instance that stops during the test stays on the list and only the retry can cover it.
 */
@SpringBootTest(
        webEnvironment = WebEnvironment.RANDOM_PORT,
        properties = "spring.cloud.loadbalancer.health-check.interval=1h")
@Import(JwtTestConfiguration.class)
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class BookingInstancesTest {

    private static final EchoService FIRST = EchoService.start("booking-1");
    private static final EchoService SECOND = EchoService.start("booking-2");
    private static final URI DEAD = addressNobodyListensOn();

    @Value("${local.server.port}")
    private int port;

    @Autowired
    private LoadBalancerClientFactory loadBalancers;

    private WebTestClient client;

    @DynamicPropertySource
    static void bookingInstances(DynamicPropertyRegistry registry) {
        String instances = "spring.cloud.discovery.client.simple.instances.booking-service";
        registry.add(instances + "[0].uri", FIRST::uri);
        registry.add(instances + "[1].uri", SECOND::uri);
        registry.add(instances + "[2].uri", () -> DEAD);
    }

    @AfterAll
    static void stopInstances() {
        FIRST.stop();
        SECOND.stop();
    }

    @BeforeEach
    void connect() {
        client =
                WebTestClient.bindToServer().baseUrl("http://localhost:" + port).build();
    }

    @Test
    @Order(1)
    void checksEachInstanceAndLeavesTheDeadOneOutOfTheTurn() {
        ReactiveLoadBalancer<ServiceInstance> balancer = loadBalancers.getInstance("booking-service");

        await().atMost(Duration.ofSeconds(15)).untilAsserted(() -> {
            Set<URI> chosen = new HashSet<>();
            for (int pick = 0; pick < 6; pick++) {
                Response<ServiceInstance> response =
                        Mono.from(balancer.choose()).block(Duration.ofSeconds(10));
                chosen.add(response.getServer().getUri());
            }
            assertThat(chosen).containsExactlyInAnyOrder(FIRST.uri(), SECOND.uri());
        });
    }

    @Test
    @Order(2)
    void takesTurnsBetweenTheLiveInstances() {
        List<String> servedBy = new ArrayList<>();
        for (int request = 0; request < 4; request++) {
            servedBy.add(servedBy(HttpMethod.GET, "/api/booking/events/e1/seats"));
        }

        assertThat(servedBy).containsOnly("booking-1", "booking-2");
        assertThat(Collections.frequency(servedBy, "booking-1")).isEqualTo(2);
    }

    @Test
    @Order(3)
    void sendsTheRequestToTheOtherInstanceWhenOneRefusesTheConnection() {
        SECOND.stop();

        for (HttpMethod method : List.of(
                HttpMethod.GET,
                HttpMethod.POST,
                HttpMethod.PUT,
                HttpMethod.DELETE,
                HttpMethod.GET,
                HttpMethod.POST,
                HttpMethod.PUT,
                HttpMethod.DELETE)) {
            assertThat(servedBy(method, "/api/booking/orders/o1")).isEqualTo("booking-1");
        }
    }

    private String servedBy(HttpMethod method, String uri) {
        return client.method(method)
                .uri(uri)
                .headers(headers -> headers.setBearerAuth(Tokens.customer()))
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .returnResult()
                .getResponseHeaders()
                .getFirst(EchoService.SERVICE_HEADER);
    }

    private static URI addressNobodyListensOn() {
        try (ServerSocket socket = new ServerSocket(0, 1, InetAddress.getLoopbackAddress())) {
            return URI.create("http://127.0.0.1:" + socket.getLocalPort());
        } catch (IOException exception) {
            throw new UncheckedIOException(exception);
        }
    }
}
