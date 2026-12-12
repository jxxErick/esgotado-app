package br.dev.erick.soldout.gateway;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Flux;

/**
 * Holds and the waiting room take 5 requests a second per user with bursts of 10 (docs/02-design.md §10). Each burst
 * fires all its requests at once. The bucket counts time in whole seconds, so a burst that crosses into the next second
 * also gets that second's 5 tokens.
 */
@GatewayTest
class RateLimitTest {

    private static final int BURST = 10;
    private static final int PER_SECOND = 5;
    private static final int REQUESTS = 30;

    @Value("${local.server.port}")
    private int port;

    private WebClient client;

    @BeforeEach
    void connect() {
        client = WebClient.create("http://localhost:" + port);
    }

    @Test
    void letsABurstThroughAndThenAnswers429WithProblemDetails() {
        List<ResponseEntity<String>> answers = burst(HttpMethod.POST, "/api/booking/holds", Tokens.customer());

        assertThat(count(answers, 200)).isBetween((long) BURST, (long) BURST + PER_SECOND);
        ResponseEntity<String> refused = answers.stream()
                .filter(answer -> answer.getStatusCode().value() == 429)
                .findFirst()
                .orElseThrow();
        HttpHeaders headers = refused.getHeaders();
        assertThat(headers.getContentType()).isEqualTo(MediaType.APPLICATION_PROBLEM_JSON);
        assertThat(headers.getFirst(HttpHeaders.RETRY_AFTER)).isEqualTo("1");
        assertThat(headers.getFirst("X-RateLimit-Remaining")).isEqualTo("0");
        assertThat(headers.getFirst(EchoService.SERVICE_HEADER)).isNull();
        assertThat(refused.getBody())
                .contains(
                        "\"type\":\"urn:soldout:problem:too-many-requests\"",
                        "\"title\":\"Muitas tentativas\"",
                        "\"status\":429");
    }

    @Test
    void limitsTheWaitingRoomToo() {
        List<ResponseEntity<String>> answers = burst(HttpMethod.GET, "/api/booking/waiting-room/e1", Tokens.customer());

        assertThat(count(answers, 200)).isBetween((long) BURST, (long) BURST + PER_SECOND);
        assertThat(count(answers, 429)).isGreaterThanOrEqualTo((long) REQUESTS - BURST - PER_SECOND);
    }

    @Test
    void givesEachUserABucketOfTheirOwn() {
        burst(HttpMethod.POST, "/api/booking/holds", Tokens.customer());

        assertThat(count(burst(HttpMethod.POST, "/api/booking/holds", Tokens.customer()), 200))
                .isGreaterThanOrEqualTo(BURST);
    }

    @Test
    void keepsTheBucketsOfEachRouteApartAndLeavesTheOtherRoutesAlone() {
        String token = Tokens.customer();
        burst(HttpMethod.POST, "/api/booking/holds", token);

        assertThat(count(burst(HttpMethod.GET, "/api/booking/waiting-room/e1", token), 200))
                .isGreaterThanOrEqualTo(BURST);
        assertThat(count(burst(HttpMethod.GET, "/api/booking/orders", token), 200))
                .isEqualTo(REQUESTS);
    }

    private List<ResponseEntity<String>> burst(HttpMethod method, String uri, String token) {
        return Flux.range(0, REQUESTS)
                .flatMap(
                        request -> client.method(method)
                                .uri(uri)
                                .headers(headers -> headers.setBearerAuth(token))
                                .exchangeToMono(response -> response.toEntity(String.class)),
                        REQUESTS)
                .collectList()
                .block(Duration.ofSeconds(30));
    }

    private static long count(List<ResponseEntity<String>> answers, int status) {
        return answers.stream()
                .filter(answer -> answer.getStatusCode().value() == status)
                .count();
    }
}
