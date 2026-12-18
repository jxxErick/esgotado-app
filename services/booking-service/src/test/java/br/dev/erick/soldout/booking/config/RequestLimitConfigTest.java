package br.dev.erick.soldout.booking.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.booking.config.RequestLimitConfig.RequestLimitFilter;
import jakarta.servlet.FilterChain;
import java.time.Duration;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class RequestLimitConfigTest {

    /** One request at a time; the patient filter lets the next one wait for as long as the test needs. */
    private final RequestLimitFilter patient = new RequestLimitFilter(1, 10, Duration.ofSeconds(5));

    private final RequestLimitFilter hurried = new RequestLimitFilter(1, 10, Duration.ofMillis(200));

    /** One running and one waiting at most, each for as long as the test needs. */
    private final RequestLimitFilter oneInLine = new RequestLimitFilter(1, 1, Duration.ofSeconds(5));

    @Test
    void aRequestWaitsForTheOneRunningAndGoesInWhenItEnds() throws Exception {
        CountDownLatch running = new CountDownLatch(1);
        CountDownLatch finish = new CountDownLatch(1);
        CompletableFuture<MockHttpServletResponse> first = send(patient, "/holds", (request, response) -> {
            running.countDown();
            await(finish);
        });
        assertThat(running.await(5, TimeUnit.SECONDS)).isTrue();

        CompletableFuture<MockHttpServletResponse> second = send(patient, "/holds", (request, response) -> {});
        Thread.sleep(50);
        assertThat(second).isNotDone();
        finish.countDown();

        assertThat(first.get(5, TimeUnit.SECONDS).getStatus()).isEqualTo(200);
        assertThat(second.get(5, TimeUnit.SECONDS).getStatus()).isEqualTo(200);
    }

    @Test
    void aRequestThatWaitsTooLongGetsBusyWithRetryAfter() throws Exception {
        CountDownLatch running = new CountDownLatch(1);
        CountDownLatch finish = new CountDownLatch(1);
        send(hurried, "/holds", (request, response) -> {
            running.countDown();
            await(finish);
        });
        assertThat(running.await(5, TimeUnit.SECONDS)).isTrue();

        MockHttpServletResponse busy =
                send(hurried, "/events/1/seats", (request, response) -> {}).get(5, TimeUnit.SECONDS);
        finish.countDown();

        assertThat(busy.getStatus()).isEqualTo(503);
        assertThat(busy.getHeader("Retry-After")).isEqualTo("1");
        assertThat(busy.getContentType()).startsWith("application/problem+json");
        assertThat(busy.getContentAsString()).contains("urn:soldout:problem:busy");
    }

    @Test
    void aFullLineTurnsTheNextOneAwayAtOnce() throws Exception {
        CountDownLatch running = new CountDownLatch(1);
        CountDownLatch finish = new CountDownLatch(1);
        CompletableFuture<MockHttpServletResponse> first = send(oneInLine, "/holds", (request, response) -> {
            running.countDown();
            await(finish);
        });
        assertThat(running.await(5, TimeUnit.SECONDS)).isTrue();
        CompletableFuture<MockHttpServletResponse> second = send(oneInLine, "/holds", (request, response) -> {});
        Thread.sleep(100);
        assertThat(second).isNotDone();

        long start = System.nanoTime();
        MockHttpServletResponse third =
                send(oneInLine, "/events/1/seats", (request, response) -> {}).get(5, TimeUnit.SECONDS);
        Duration turnedAwayIn = Duration.ofNanos(System.nanoTime() - start);
        finish.countDown();

        assertThat(third.getStatus()).isEqualTo(503);
        assertThat(third.getHeader("Retry-After")).isEqualTo("1");
        assertThat(turnedAwayIn).isLessThan(Duration.ofSeconds(1));
        assertThat(first.get(5, TimeUnit.SECONDS).getStatus()).isEqualTo(200);
        assertThat(second.get(5, TimeUnit.SECONDS).getStatus()).isEqualTo(200);
    }

    @Test
    void withNobodyWaitingARequestGoesInEvenWithoutRoomInTheLine() throws Exception {
        RequestLimitFilter noLine = new RequestLimitFilter(1, 0, Duration.ofSeconds(5));

        assertThat(send(noLine, "/holds", (request, response) -> {})
                        .get(1, TimeUnit.SECONDS)
                        .getStatus())
                .isEqualTo(200);
    }

    @Test
    void theLiveMapAndTheHealthChecksNeverWait() throws Exception {
        CountDownLatch running = new CountDownLatch(1);
        CountDownLatch finish = new CountDownLatch(1);
        send(hurried, "/holds", (request, response) -> {
            running.countDown();
            await(finish);
        });
        assertThat(running.await(5, TimeUnit.SECONDS)).isTrue();

        MockHttpServletResponse stream = send(hurried, "/events/1/seats/stream", (request, response) -> {})
                .get(1, TimeUnit.SECONDS);
        MockHttpServletResponse health = send(hurried, "/actuator/health/readiness", (request, response) -> {})
                .get(1, TimeUnit.SECONDS);
        finish.countDown();

        assertThat(stream.getStatus()).isEqualTo(200);
        assertThat(health.getStatus()).isEqualTo(200);
    }

    @Test
    void aRequestThatFailsGivesItsPlaceBack() throws Exception {
        FilterChain failing = (request, response) -> {
            throw new IllegalStateException("boom");
        };
        assertThatThrownBy(() -> hurried.doFilter(
                        new MockHttpServletRequest("POST", "/holds"), new MockHttpServletResponse(), failing))
                .isInstanceOf(IllegalStateException.class);

        assertThat(send(hurried, "/holds", (request, response) -> {})
                        .get(1, TimeUnit.SECONDS)
                        .getStatus())
                .isEqualTo(200);
    }

    private static CompletableFuture<MockHttpServletResponse> send(
            RequestLimitFilter filter, String path, FilterChain chain) {
        return CompletableFuture.supplyAsync(
                () -> {
                    MockHttpServletRequest request = new MockHttpServletRequest("GET", path);
                    MockHttpServletResponse response = new MockHttpServletResponse();
                    try {
                        filter.doFilter(request, response, chain);
                    } catch (Exception exception) {
                        throw new IllegalStateException(exception);
                    }
                    return response;
                },
                runnable -> Thread.ofVirtual().start(runnable));
    }

    private static void await(CountDownLatch latch) {
        try {
            latch.await(5, TimeUnit.SECONDS);
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        }
    }
}
