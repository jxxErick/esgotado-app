package br.dev.erick.soldout.payment.client;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.payment.config.PspClientConfig;
import br.dev.erick.soldout.payment.config.PspProperties;
import br.dev.erick.soldout.payment.exception.PspRejectedException;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.RefundOrder;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import io.github.resilience4j.circuitbreaker.CallNotPermittedException;
import io.micrometer.observation.ObservationRegistry;
import java.io.IOException;
import java.math.BigDecimal;
import java.net.InetSocketAddress;
import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** The bank client against a real HTTP server: the headers, the JSON, the timeouts, the retry and the circuit. */
class HttpPspClientTest {

    private static final String CHARGE = """
            {"chargeId":"ch_1","reference":"order-1","method":"PIX","amount":297.00,"status":"PENDING",\
            "pixCopyPaste":"000201...6304ABCD","merchantName":"Esgotado Ingressos",\
            "createdAt":"2026-12-12T15:00:00Z","expiresAt":"2026-12-12T15:10:00Z","paidAt":null}""";
    private static final String ALREADY_PAID = """
            {"type":"urn:soldout:problem:charge-already-paid","title":"Conflito","status":409,\
            "detail":"Essa cobrança já foi paga."}""";
    private static final ChargeOrder ORDER = new ChargeOrder(
            UUID.randomUUID(),
            "order-1",
            new BigDecimal("297.00"),
            PaymentMethod.PIX,
            Instant.parse("2026-12-12T15:10:00Z"));

    private final List<Answer> script = new CopyOnWriteArrayList<>();
    private final List<Request> requests = new CopyOnWriteArrayList<>();
    private HttpServer server;
    private HttpPspClient client;

    @BeforeEach
    void startTheBank() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", this::answer);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.start();
        PspProperties properties = new PspProperties(
                URI.create("http://127.0.0.1:" + server.getAddress().getPort()),
                "test-api-key",
                "test-webhook-secret",
                Duration.ofSeconds(1),
                Duration.ofMillis(300),
                3,
                Duration.ofMillis(10),
                50,
                4,
                4,
                Duration.ofMinutes(1));
        PspClientConfig config = new PspClientConfig();
        client = new HttpPspClient(
                config.pspApiClient(properties, ObservationRegistry.NOOP),
                config.pspCircuitBreaker(properties),
                config.pspRetry(properties));
    }

    @AfterEach
    void stopTheBank() {
        server.stop(0);
    }

    @Test
    void createsTheChargeWithTheMerchantKeyAndThePaymentAsIdempotencyKey() {
        script.add(new Answer(201, CHARGE));

        CreatedCharge charge = client.createCharge(ORDER);

        assertThat(charge).isEqualTo(new CreatedCharge("ch_1", "000201...6304ABCD"));
        Request request = requests.getFirst();
        assertThat(request.line()).isEqualTo("POST /charges");
        assertThat(request.apiKey()).isEqualTo("test-api-key");
        assertThat(request.idempotencyKey()).isEqualTo(ORDER.paymentId().toString());
        assertThat(request.body())
                .contains("\"reference\":\"order-1\"")
                .contains("\"amount\":297.00")
                .contains("\"method\":\"PIX\"")
                .contains("\"expiresAt\":\"2026-12-12T15:10:00Z\"");
    }

    @Test
    void triesABankErrorAgainWithTheSameIdempotencyKey() {
        script.addAll(List.of(new Answer(503, "{}"), new Answer(502, "{}"), new Answer(201, CHARGE)));

        assertThat(client.createCharge(ORDER).chargeId()).isEqualTo("ch_1");
        assertThat(requests)
                .hasSize(3)
                .extracting(Request::idempotencyKey)
                .containsOnly(ORDER.paymentId().toString());
    }

    @Test
    void givesUpAfterTheLastTry() {
        script.add(new Answer(503, "{}"));

        assertThatThrownBy(() -> client.createCharge(ORDER)).isInstanceOf(PspUnavailableException.class);
        assertThat(requests).hasSize(3);
    }

    @Test
    void aSlowBankTimesOut() {
        script.add(new Answer(201, CHARGE, Duration.ofSeconds(1)));

        assertThatThrownBy(() -> client.createCharge(ORDER)).isInstanceOf(PspUnavailableException.class);
    }

    @Test
    void aRefusalIsTheBanksAnswerAndIsNotTriedAgain() {
        script.add(new Answer(422, "{\"title\":\"Dados inválidos\"}"));

        assertThatThrownBy(() -> client.createCharge(ORDER))
                .isInstanceOfSatisfying(
                        PspRejectedException.class,
                        refused -> assertThat(refused.getStatus()).isEqualTo(422));
        assertThat(requests).hasSize(1);
    }

    @Test
    void tellsACancelledChargeFromOneAlreadyPaidOrClosed() {
        script.addAll(List.of(
                new Answer(200, "{\"chargeId\":\"ch_1\",\"status\":\"CANCELLED\"}"),
                new Answer(200, "{\"chargeId\":\"ch_1\",\"status\":\"EXPIRED\"}"),
                new Answer(409, ALREADY_PAID),
                new Answer(409, "{\"type\":\"urn:soldout:problem:conflict\"}")));

        assertThat(client.cancelCharge("ch_1")).isEqualTo(CancelOutcome.CANCELLED);
        assertThat(client.cancelCharge("ch_1")).isEqualTo(CancelOutcome.ALREADY_CLOSED);
        assertThat(client.cancelCharge("ch_1")).isEqualTo(CancelOutcome.ALREADY_PAID);
        assertThatThrownBy(() -> client.cancelCharge("ch_1")).isInstanceOf(PspRejectedException.class);
        assertThat(requests.getFirst().line()).isEqualTo("POST /charges/ch_1/cancel");
        assertThat(requests.getFirst().apiKey()).isEqualTo("test-api-key");
    }

    @Test
    void refundsWithTheRefundAsIdempotencyKey() {
        UUID refundId = UUID.randomUUID();
        script.add(
                new Answer(
                        201,
                        "{\"refundId\":\"rf_1\",\"chargeId\":\"ch_1\",\"amount\":297.00,\"refundedAt\":\"2026-12-12T15:20:00Z\"}"));

        assertThat(client.refund(new RefundOrder(refundId, "ch_1")).refundId()).isEqualTo("rf_1");
        assertThat(requests.getFirst().line()).isEqualTo("POST /charges/ch_1/refunds");
        assertThat(requests.getFirst().idempotencyKey()).isEqualTo(refundId.toString());
    }

    @Test
    void theCircuitOpensAndStopsCallingABankThatKeepsFailing() {
        script.add(new Answer(503, "{}"));

        assertThatThrownBy(() -> client.createCharge(ORDER)).isInstanceOf(PspUnavailableException.class);
        assertThatThrownBy(() -> client.createCharge(ORDER)).isInstanceOf(PspUnavailableException.class);
        assertThatThrownBy(() -> client.createCharge(ORDER))
                .isInstanceOf(PspUnavailableException.class)
                .hasCauseInstanceOf(CallNotPermittedException.class);
        // 3 tries, then the fourth failure fills the window and opens the circuit: nothing more reaches the bank
        assertThat(requests).hasSize(4);
    }

    @Test
    void refusalsDoNotOpenTheCircuit() {
        script.add(new Answer(422, "{}"));

        for (int call = 0; call < 6; call++) {
            assertThatThrownBy(() -> client.createCharge(ORDER)).isInstanceOf(PspRejectedException.class);
        }
        assertThat(requests).hasSize(6);
    }

    /** Answers each request with the next scripted answer; the last one repeats. */
    private void answer(HttpExchange exchange) throws IOException {
        requests.add(new Request(
                exchange.getRequestMethod() + " " + exchange.getRequestURI().getPath(),
                exchange.getRequestHeaders().getFirst("X-Api-Key"),
                exchange.getRequestHeaders().getFirst("Idempotency-Key"),
                new String(exchange.getRequestBody().readAllBytes(), UTF_8)));
        Answer answer = script.get(Math.min(requests.size(), script.size()) - 1);
        try {
            Thread.sleep(answer.delay());
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        }
        byte[] body = answer.body().getBytes(UTF_8);
        exchange.getResponseHeaders().add("Content-Type", "application/json");
        exchange.sendResponseHeaders(answer.status(), body.length);
        exchange.getResponseBody().write(body);
        exchange.close();
    }

    private record Request(String line, String apiKey, String idempotencyKey, String body) {}

    private record Answer(int status, String body, Duration delay) {

        Answer(int status, String body) {
            this(status, body, Duration.ZERO);
        }
    }
}
