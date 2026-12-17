package br.dev.erick.soldout.psp.service;

import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static br.dev.erick.soldout.psp.PspFixtures.WEBHOOK_SECRET;
import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.psp.MutableClock;
import br.dev.erick.soldout.psp.PspFixtures;
import br.dev.erick.soldout.psp.TestTracing;
import br.dev.erick.soldout.psp.client.WebhookClient;
import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.exception.WebhookDeliveryException;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.PixCopyPaste;
import br.dev.erick.soldout.psp.model.SignedWebhook;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.WebhookDeliveryRepository;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.TraceContext;
import io.micrometer.tracing.Tracer;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class WebhookServiceTest {

    private static final Charge CHARGE = Charge.pix(
            UUID.randomUUID(),
            "order-1",
            new BigDecimal("396.00"),
            new PixCopyPaste("000201"),
            NOW,
            NOW.plus(Duration.ofMinutes(15)));

    private final MutableClock clock = new MutableClock(NOW);
    private final WebhookDeliveryRepository deliveries = new WebhookDeliveryRepository();
    private final List<SignedWebhook> attempts = new ArrayList<>();
    private final Tracer tracer = TestTracing.tracer();
    private final List<String> sentInTraces = new ArrayList<>();
    private boolean merchantDown;

    private final WebhookClient client = webhook -> {
        attempts.add(webhook);
        TraceContext trace = tracer.currentTraceContext().context();
        sentInTraces.add(trace == null ? null : trace.traceId());
        if (merchantDown) {
            throw new WebhookDeliveryException("connection refused", null);
        }
    };

    private WebhookService service(PspProperties properties) {
        return service(properties, PspFixtures.calm());
    }

    private WebhookService service(PspProperties properties, ChaosService chaos) {
        return new WebhookService(
                deliveries,
                client,
                new WebhookSigner(properties),
                chaos,
                new TraceHandoff(tracer),
                JsonMapper.builder().build(),
                properties,
                clock);
    }

    @Test
    void deliversAWebhookTheMerchantCanCheck() throws Exception {
        WebhookService service = service(PspFixtures.properties());

        service.notify(CHARGE, WebhookType.PAID);
        service.deliverDue();

        assertThat(attempts).hasSize(1);
        SignedWebhook webhook = attempts.getFirst();
        assertThat(webhook.timestamp()).isEqualTo(NOW.getEpochSecond());
        assertThat(webhook.signature()).isEqualTo("sha256=" + hmac(webhook.timestamp() + "." + webhook.body()));
        assertThat(webhook.body())
                .contains("\"eventId\":\"" + webhook.eventId() + "\"")
                .contains("\"type\":\"charge.paid\"")
                .contains("\"chargeId\":\"" + CHARGE.getId() + "\"")
                .contains("\"reference\":\"order-1\"");
        assertThat(deliveries.count()).isZero();
    }

    @Test
    void triesAgainWithTheSameEventAfterAPauseThatDoubles() {
        WebhookService service = service(PspFixtures.properties());
        merchantDown = true;
        service.notify(CHARGE, WebhookType.PAID);

        service.deliverDue();
        clock.advance(Duration.ofMillis(999));
        service.deliverDue();
        assertThat(attempts).hasSize(1);

        clock.advance(Duration.ofMillis(1));
        service.deliverDue();
        clock.advance(Duration.ofSeconds(2));
        service.deliverDue();
        assertThat(attempts).hasSize(3);

        merchantDown = false;
        clock.advance(Duration.ofSeconds(4));
        service.deliverDue();

        assertThat(attempts).hasSize(4);
        assertThat(attempts)
                .extracting(SignedWebhook::eventId)
                .containsOnly(attempts.getFirst().eventId());
        assertThat(attempts.getLast().timestamp()).isEqualTo(NOW.plusSeconds(7).getEpochSecond());
        assertThat(deliveries.count()).isZero();
    }

    @Test
    void neverWaitsLongerThanTheLongestPause() {
        WebhookService service = service(PspFixtures.properties());
        merchantDown = true;
        service.notify(CHARGE, WebhookType.PAID);

        // Fails at 0s, 1s, 3s, 7s, 15s and 31s; the next pause would be 32s
        for (long second : new long[] {0, 1, 2, 4, 8, 16}) {
            clock.advance(Duration.ofSeconds(second));
            service.deliverDue();
        }

        assertThat(attempts).hasSize(6);
        assertThat(deliveries.findDueAt(NOW.plusSeconds(61)).getFirst().getNextAttemptAt())
                .isEqualTo(NOW.plusSeconds(61));
    }

    @Test
    void givesUpAfterTheLastAttempt() {
        WebhookService service = service(PspFixtures.properties(0.0, 3));
        merchantDown = true;
        service.notify(CHARGE, WebhookType.PAID);

        for (int attempt = 0; attempt < 5; attempt++) {
            service.deliverDue();
            clock.advance(Duration.ofMinutes(1));
        }

        assertThat(attempts).hasSize(3);
        assertThat(deliveries.count()).isZero();
    }

    private static String hmac(String content) throws Exception {
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(WEBHOOK_SECRET.getBytes(UTF_8), "HmacSHA256"));
        return HexFormat.of().formatHex(mac.doFinal(content.getBytes(UTF_8)));
    }

    @Test
    void aDelayedWebhookWaitsBeforeItsFirstTryAndKeepsTheTimeOfTheEvent() {
        ChaosSettings late = new ChaosSettings(Duration.ZERO, 0, false, Duration.ofSeconds(45), 0);
        WebhookService service = service(PspFixtures.properties(), PspFixtures.chaos(late, 0.5));
        service.notify(CHARGE, WebhookType.PAID);

        clock.advance(Duration.ofSeconds(44));
        service.deliverDue();
        assertThat(attempts).isEmpty();

        clock.advance(Duration.ofSeconds(1));
        service.deliverDue();
        assertThat(attempts).hasSize(1);
        assertThat(attempts.getFirst().timestamp())
                .isEqualTo(NOW.plusSeconds(45).getEpochSecond());
        assertThat(JsonMapper.builder()
                        .build()
                        .readTree(attempts.getFirst().body())
                        .get("occurredAt")
                        .asString())
                .isEqualTo(NOW.toString());
    }

    @Test
    void aDuplicatedWebhookGoesTwiceWithTheSameEventAndBody() {
        ChaosSettings twice = new ChaosSettings(Duration.ZERO, 0, true, Duration.ZERO, 0);
        WebhookService service = service(PspFixtures.properties(), PspFixtures.chaos(twice, 0.5));

        service.notify(CHARGE, WebhookType.PAID);
        service.deliverDue();

        assertThat(attempts).hasSize(2);
        assertThat(attempts.get(1).eventId()).isEqualTo(attempts.get(0).eventId());
        assertThat(attempts.get(1).body()).isEqualTo(attempts.get(0).body());
        assertThat(deliveries.count()).isZero();
    }

    @Test
    void theWebhookGoesInTheTraceOfTheRequestThatCausedIt() {
        WebhookService service = service(PspFixtures.properties());
        Span payment = tracer.nextSpan().name("pay in the bank app").start();
        try (Tracer.SpanInScope scope = tracer.withSpan(payment)) {
            service.notify(CHARGE, WebhookType.PAID);
        } finally {
            payment.end();
        }

        service.deliverDue();

        assertThat(sentInTraces).containsExactly(payment.context().traceId());
    }

    @Test
    void aWebhookAJobRaisesGoesInTheTraceThatCreatedTheCharge() {
        WebhookService service = service(PspFixtures.properties());
        Charge card = Charge.card(UUID.randomUUID(), "order-2", new BigDecimal("120.00"), NOW);
        card.keepTrace("00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-01");

        service.notify(card, WebhookType.PAID);
        service.deliverDue();

        assertThat(sentInTraces).containsExactly("0af7651916cd43dd8448eb211c80319c");
        assertThat(tracer.currentTraceContext().context()).isNull();
    }
}
