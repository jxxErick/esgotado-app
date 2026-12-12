package br.dev.erick.soldout.payment;

import static br.dev.erick.soldout.payment.controller.Logins.customer;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.signature;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.signedWebhook;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.webhookBody;
import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.timeout;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import br.dev.erick.soldout.payment.model.RefundReceipt;
import br.dev.erick.soldout.payment.service.ChargeService;
import com.jayway.jsonpath.JsonPath;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.apache.kafka.common.header.Header;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/** The payment's side of the saga, with booking played by hand on Kafka and the bank by a mock (T3.3, T3.4, T3.7). */
@IntegrationTest
class PaymentFlowIntegrationTest {

    private static final Duration WAIT = Duration.ofSeconds(20);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private KafkaTemplate<String, String> kafkaTemplate;

    @Autowired
    private ConsumerFactory<String, String> consumerFactory;

    @Autowired
    private PspClient psp;

    @Autowired
    private ChargeService charges;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void aPaidPixApprovesThePaymentAndTellsBookingOnce() throws Exception {
        UUID orderId = UUID.randomUUID();
        UUID buyer = UUID.randomUUID();
        given(psp.createCharge(any())).willReturn(new CreatedCharge("ch_" + orderId, "000201-" + orderId));

        publishOrderEvent(orderId, "OrderPlaced", placed(orderId, buyer, "PIX"));

        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");
        mockMvc.perform(get("/orders/{orderId}", orderId).with(customer(buyer)))
                .andExpect(jsonPath("$.pixCopyPaste").value("000201-" + orderId))
                .andExpect(jsonPath("$.amount").value(297.00));

        UUID eventId = UUID.randomUUID();
        String paid = webhookBody(eventId, "charge.paid", "ch_" + orderId, orderId);
        postWebhook(eventId, paid).andExpect(status().isNoContent());
        // The bank did not get the answer and sends it again
        postWebhook(eventId, paid).andExpect(status().isNoContent());

        awaitPaymentStatus(buyer, orderId, "APPROVED");
        ConsumerRecord<String, String> approved = awaitPaymentEvent(orderId, "PaymentApproved");
        assertThat(JsonPath.<String>read(approved.value(), "$.orderId")).isEqualTo(orderId.toString());
        assertThat(JsonPath.<Double>read(approved.value(), "$.amount")).isEqualTo(297.00);
        assertThat(outboxCount(orderId, "PaymentApproved")).isOne();
    }

    @Test
    void aChargeTheBankDidNotTakeIsTriedAgainByTheJob() throws Exception {
        UUID orderId = UUID.randomUUID();
        UUID buyer = UUID.randomUUID();
        given(psp.createCharge(any()))
                .willThrow(new PspUnavailableException("bank down", null))
                .willReturn(new CreatedCharge("ch_" + orderId, "000201-" + orderId));

        publishOrderEvent(orderId, "OrderPlaced", placed(orderId, buyer, "PIX"));

        await().atMost(WAIT).until(() -> attempts(orderId) == 1);
        awaitPaymentStatus(buyer, orderId, "PENDING");

        jdbc.update("update payment set next_attempt_at = now() - interval '1 second' where order_id = ?", orderId);
        charges.retryDue();

        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");
    }

    @Test
    void anExpiredOrderCancelsItsChargeAndALatePaymentGoesBack() throws Exception {
        UUID orderId = UUID.randomUUID();
        UUID buyer = UUID.randomUUID();
        String chargeId = "ch_" + orderId;
        given(psp.createCharge(any())).willReturn(new CreatedCharge(chargeId, "000201-" + orderId));
        given(psp.cancelCharge(chargeId)).willReturn(CancelOutcome.ALREADY_PAID);
        given(psp.refund(any())).willReturn(new RefundReceipt("rf_" + orderId));
        publishOrderEvent(orderId, "OrderPlaced", placed(orderId, buyer, "PIX"));
        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");

        publishOrderEvent(orderId, "OrderExpired", "{\"orderId\":\"%s\"}".formatted(orderId));

        awaitPaymentStatus(buyer, orderId, "CANCELLED");
        verify(psp, timeout(WAIT.toMillis())).cancelCharge(chargeId);

        // The customer paid just before the cancel reached the bank: the money wins
        UUID paidEvent = UUID.randomUUID();
        postWebhook(paidEvent, webhookBody(paidEvent, "charge.paid", chargeId, orderId))
                .andExpect(status().isNoContent());
        awaitPaymentStatus(buyer, orderId, "APPROVED");
        awaitPaymentEvent(orderId, "PaymentApproved");

        publishOrderEvent(
                orderId, "RefundRequested", "{\"orderId\":\"%s\",\"reason\":\"ORDER_EXPIRED\"}".formatted(orderId));

        await().atMost(WAIT).until(() -> ("rf_" + orderId).equals(refundColumn(orderId, "psp_refund_id")));
        verify(psp).refund(argThat(order -> order.chargeId().equals(chargeId)));

        UUID refundedEvent = UUID.randomUUID();
        postWebhook(refundedEvent, webhookBody(refundedEvent, "charge.refunded", chargeId, orderId))
                .andExpect(status().isNoContent());

        awaitPaymentStatus(buyer, orderId, "REFUNDED");
        assertThat(refundColumn(orderId, "status")).isEqualTo("COMPLETED");
        ConsumerRecord<String, String> refunded = awaitPaymentEvent(orderId, "PaymentRefunded");
        assertThat(JsonPath.<String>read(refunded.value(), "$.orderId")).isEqualTo(orderId.toString());
    }

    @Test
    void aDeclinedCardTellsBookingWhy() throws Exception {
        UUID orderId = UUID.randomUUID();
        UUID buyer = UUID.randomUUID();
        given(psp.createCharge(any())).willReturn(new CreatedCharge("ch_" + orderId, null));
        publishOrderEvent(orderId, "OrderPlaced", placed(orderId, buyer, "CARD"));
        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");

        UUID eventId = UUID.randomUUID();
        postWebhook(eventId, webhookBody(eventId, "charge.declined", "ch_" + orderId, orderId))
                .andExpect(status().isNoContent());

        awaitPaymentStatus(buyer, orderId, "DECLINED");
        ConsumerRecord<String, String> declined = awaitPaymentEvent(orderId, "PaymentDeclined");
        assertThat(JsonPath.<String>read(declined.value(), "$.reason")).isEqualTo("CARD_DECLINED");
    }

    @Test
    void aForgedWebhookChangesNothing() throws Exception {
        UUID orderId = UUID.randomUUID();
        UUID buyer = UUID.randomUUID();
        given(psp.createCharge(any())).willReturn(new CreatedCharge("ch_" + orderId, "000201-" + orderId));
        publishOrderEvent(orderId, "OrderPlaced", placed(orderId, buyer, "PIX"));
        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");

        UUID eventId = UUID.randomUUID();
        String body = webhookBody(eventId, "charge.paid", "ch_" + orderId, orderId);
        String timestamp = Long.toString(Instant.now().getEpochSecond());
        mockMvc.perform(post("/webhooks/psp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Psp-Event-Id", eventId.toString())
                        .header("X-Psp-Timestamp", timestamp)
                        .header("X-Psp-Signature", signature("guessed-secret", timestamp, body))
                        .content(body))
                .andExpect(status().isUnauthorized());

        awaitPaymentStatus(buyer, orderId, "AWAITING_PAYMENT");
        assertThat(outboxCount(orderId, "PaymentApproved")).isZero();
    }

    private static String placed(UUID orderId, UUID buyer, String method) {
        return """
                {"orderId":"%s","customerId":"%s","eventId":"%s","amount":297.00,"paymentMethod":"%s",\
                "expiresAt":"%s"}""".formatted(
                        orderId, buyer, UUID.randomUUID(), method, Instant.now().plus(Duration.ofMinutes(10)));
    }

    private void publishOrderEvent(UUID orderId, String type, String body) {
        ProducerRecord<String, String> record = new ProducerRecord<>("order.events", orderId.toString(), body);
        record.headers()
                .add("message-id", UUID.randomUUID().toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8))
                .add("occurred-at", Instant.now().toString().getBytes(UTF_8));
        kafkaTemplate.send(record).join();
    }

    private ResultActions postWebhook(UUID eventId, String body) throws Exception {
        ReceivedWebhook webhook = signedWebhook(eventId, body, Instant.now());
        return mockMvc.perform(post("/webhooks/psp")
                .contentType(MediaType.APPLICATION_JSON)
                .header("X-Psp-Event-Id", webhook.eventId())
                .header("X-Psp-Timestamp", webhook.timestamp())
                .header("X-Psp-Signature", webhook.signature())
                .content(body));
    }

    private void awaitPaymentStatus(UUID buyer, UUID orderId, String expected) {
        await().atMost(WAIT)
                .untilAsserted(
                        () -> mockMvc.perform(get("/orders/{orderId}", orderId).with(customer(buyer)))
                                .andExpect(jsonPath("$.status").value(expected)));
    }

    private Integer attempts(UUID orderId) {
        List<Integer> attempts =
                jdbc.queryForList("select attempts from payment where order_id = ?", Integer.class, orderId);
        return attempts.isEmpty() ? null : attempts.getFirst();
    }

    private String refundColumn(UUID orderId, String column) {
        List<String> values = jdbc.queryForList(
                "select refund." + column + " from refund join payment on payment.id = refund.payment_id"
                        + " where payment.order_id = ?",
                String.class,
                orderId);
        return values.isEmpty() ? null : values.getFirst();
    }

    private int outboxCount(UUID orderId, String type) {
        Integer count = jdbc.queryForObject(
                "select count(*) from outbox_message where message_key = ? and message_type = ?",
                Integer.class,
                orderId.toString(),
                type);
        return count == null ? 0 : count;
    }

    /** What the outbox relay put on payment.events for this order, read from the start of the topic. */
    private ConsumerRecord<String, String> awaitPaymentEvent(UUID orderId, String type) {
        try (Consumer<String, String> consumer =
                consumerFactory.createConsumer("payment-events-reader-" + UUID.randomUUID(), "test")) {
            List<TopicPartition> partitions = consumer.partitionsFor("payment.events").stream()
                    .map(partition -> new TopicPartition(partition.topic(), partition.partition()))
                    .toList();
            consumer.assign(partitions);
            consumer.seekToBeginning(partitions);
            List<ConsumerRecord<String, String>> seen = new ArrayList<>();
            return await().atMost(WAIT)
                    .until(
                            () -> {
                                consumer.poll(Duration.ofMillis(500)).forEach(seen::add);
                                return seen.stream()
                                        .filter(record -> orderId.toString().equals(record.key())
                                                && type.equals(header(record, "message-type")))
                                        .findFirst()
                                        .orElse(null);
                            },
                            record -> record != null);
        }
    }

    private static String header(ConsumerRecord<String, String> record, String name) {
        Header header = record.headers().lastHeader(name);
        return header == null ? null : new String(header.value(), UTF_8);
    }
}
