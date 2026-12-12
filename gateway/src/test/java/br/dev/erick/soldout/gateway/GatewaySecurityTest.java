package br.dev.erick.soldout.gateway;

import static br.dev.erick.soldout.gateway.GatewayRoutingTest.bearer;
import static org.junit.jupiter.params.provider.Arguments.arguments;

import java.util.stream.Stream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.test.web.reactive.server.WebTestClient;

/** The gateway checks every token before a private route (RNF07); the services check it again on their side. */
@GatewayTest
class GatewaySecurityTest {

    @Value("${local.server.port}")
    private int port;

    private WebTestClient client;

    @BeforeEach
    void connect() {
        client =
                WebTestClient.bindToServer().baseUrl("http://localhost:" + port).build();
    }

    @ParameterizedTest(name = "{0} {1}")
    @CsvSource({
        "GET,  /api/catalog/events",
        "GET,  /api/catalog/events/e1",
        "GET,  /api/booking/events/e1/seats",
        "GET,  /api/psp/charges/ch_1",
        "POST, /api/psp/charges/ch_1/pay"
    })
    void letsThePublicRoutesThroughWithoutAToken(HttpMethod method, String uri) {
        client.method(method)
                .uri(uri)
                .exchange()
                .expectStatus()
                .isOk()
                .expectHeader()
                .exists(EchoService.SERVICE_HEADER);
    }

    @ParameterizedTest(name = "{0} {1}")
    @CsvSource({
        "GET,    /api/catalog/events/mine",
        "POST,   /api/catalog/events",
        "GET,    /api/catalog/venues",
        "POST,   /api/booking/holds",
        "DELETE, /api/booking/holds/h1",
        "GET,    /api/booking/orders",
        "GET,    /api/booking/tickets",
        "GET,    /api/booking/waiting-room/e1",
        "GET,    /api/payments/orders/o1",
        "GET,    /api/psp/chaos",
        "PUT,    /api/psp/chaos"
    })
    void stopsPrivateRoutesWithoutAToken(HttpMethod method, String uri) {
        client.method(method)
                .uri(uri)
                .exchange()
                .expectStatus()
                .isUnauthorized()
                .expectHeader()
                .valueEquals(HttpHeaders.WWW_AUTHENTICATE, "Bearer")
                .expectHeader()
                .contentType(MediaType.APPLICATION_PROBLEM_JSON)
                .expectHeader()
                .doesNotExist(EchoService.SERVICE_HEADER)
                .expectBody()
                .jsonPath("$.type")
                .isEqualTo("urn:soldout:problem:unauthenticated")
                .jsonPath("$.title")
                .isEqualTo("Não autenticado")
                .jsonPath("$.status")
                .isEqualTo(401);
    }

    static Stream<Arguments> tokensKeycloakWouldNotAccept() {
        return Stream.of(
                arguments("expired", Tokens.expired()),
                arguments("signed with someone else's key", Tokens.signedWithAnotherKey()),
                arguments("from another issuer", Tokens.fromAnotherIssuer()),
                arguments("not a JWT", "not-a-jwt"));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("tokensKeycloakWouldNotAccept")
    void refusesTokensThatAreForgedOrExpired(String kind, String token) {
        client.get()
                .uri("/api/booking/orders")
                .headers(bearer(token))
                .exchange()
                .expectStatus()
                .isUnauthorized()
                .expectHeader()
                .valueEquals(HttpHeaders.WWW_AUTHENTICATE, "Bearer error=\"invalid_token\"")
                .expectHeader()
                .doesNotExist(EchoService.SERVICE_HEADER)
                .expectBody()
                .jsonPath("$.type")
                .isEqualTo("urn:soldout:problem:unauthenticated");
    }

    @Test
    void leavesTheChaosSwitchToAdmins() {
        client.put()
                .uri("/api/psp/chaos")
                .headers(bearer(Tokens.customer()))
                .exchange()
                .expectStatus()
                .isForbidden()
                .expectHeader()
                .contentType(MediaType.APPLICATION_PROBLEM_JSON)
                .expectHeader()
                .doesNotExist(EchoService.SERVICE_HEADER)
                .expectBody()
                .jsonPath("$.type")
                .isEqualTo("urn:soldout:problem:forbidden")
                .jsonPath("$.title")
                .isEqualTo("Acesso negado");
        client.get()
                .uri("/api/psp/chaos")
                .headers(bearer(Tokens.admin()))
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(String.class)
                .isEqualTo("GET /chaos");
    }

    @Test
    void deniesWhatLivesOutsideTheApi() {
        client.get().uri("/actuator/env").exchange().expectStatus().isUnauthorized();
        client.get()
                .uri("/actuator/env")
                .headers(bearer(Tokens.admin()))
                .exchange()
                .expectStatus()
                .isForbidden();
    }

    @Test
    void leavesTheHealthProbesOpenForDocker() {
        client.get().uri("/actuator/health/readiness").exchange().expectStatus().isOk();
    }
}
