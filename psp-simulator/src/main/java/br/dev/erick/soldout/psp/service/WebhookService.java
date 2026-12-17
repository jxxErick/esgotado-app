package br.dev.erick.soldout.psp.service;

import br.dev.erick.soldout.psp.client.WebhookClient;
import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.dto.WebhookPayload;
import br.dev.erick.soldout.psp.exception.WebhookDeliveryException;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.SignedWebhook;
import br.dev.erick.soldout.psp.model.WebhookDelivery;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.WebhookDeliveryRepository;
import io.micrometer.tracing.CurrentTraceContext;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import tools.jackson.databind.json.JsonMapper;

/**
 * Tells the merchant what happened to a charge (RF19). A webhook that does not get through goes again after a pause
 * that doubles each time, with the same event id; every attempt is signed again, so its timestamp stays fresh. In
 * chaos mode a webhook can wait before its first try, and go out twice.
 */
@Service
public class WebhookService {

    private static final Logger log = LoggerFactory.getLogger(WebhookService.class);

    private final WebhookDeliveryRepository deliveries;
    private final WebhookClient client;
    private final WebhookSigner signer;
    private final ChaosService chaos;
    private final TraceHandoff traces;
    private final JsonMapper jsonMapper;
    private final PspProperties properties;
    private final Clock clock;

    public WebhookService(
            WebhookDeliveryRepository deliveries,
            WebhookClient client,
            WebhookSigner signer,
            ChaosService chaos,
            TraceHandoff traces,
            JsonMapper jsonMapper,
            PspProperties properties,
            Clock clock) {
        this.deliveries = deliveries;
        this.client = client;
        this.signer = signer;
        this.chaos = chaos;
        this.traces = traces;
        this.jsonMapper = jsonMapper;
        this.properties = properties;
        this.clock = clock;
    }

    /**
     * The event keeps the time it happened, however late the webhook leaves, and the trace that caused it: the request
     * at hand, or the one that created the charge when a job answers (the card, the expiry).
     */
    public void notify(Charge charge, WebhookType type) {
        Instant now = clock.instant();
        WebhookPayload payload = new WebhookPayload(
                UUID.randomUUID(), type.code(), charge.getId(), charge.getReference(), charge.getAmount(), now);
        String body = jsonMapper.writeValueAsString(payload);
        ChaosSettings settings = chaos.current();
        Instant firstAttemptAt = now.plus(settings.webhookDelay());
        String request = traces.current();
        String traceparent = request != null ? request : charge.getTraceparent();
        deliveries.add(new WebhookDelivery(payload.eventId(), body, traceparent, firstAttemptAt));
        if (settings.duplicateWebhooks()) {
            deliveries.add(new WebhookDelivery(payload.eventId(), body, traceparent, firstAttemptAt));
        }
    }

    @Scheduled(fixedDelayString = "${soldout.psp.job-interval}")
    public void deliverDue() {
        Instant now = clock.instant();
        deliveries.findDueAt(now).forEach(delivery -> deliver(delivery, now));
    }

    private void deliver(WebhookDelivery delivery, Instant now) {
        long timestamp = now.getEpochSecond();
        String signature = signer.sign(timestamp, delivery.getBody());
        // The call to the merchant joins the trace of the event, and its traceparent goes along
        try (CurrentTraceContext.Scope scope = traces.resume(delivery.getTraceparent())) {
            client.deliver(new SignedWebhook(delivery.getEventId(), timestamp, signature, delivery.getBody()));
            deliveries.remove(delivery);
        } catch (WebhookDeliveryException failure) {
            retryLater(delivery, now, failure);
        }
    }

    private void retryLater(WebhookDelivery delivery, Instant now, WebhookDeliveryException failure) {
        if (delivery.getFailedAttempts() + 1 >= properties.webhookMaxAttempts()) {
            deliveries.remove(delivery);
            log.warn("Gave up on webhook {} after {} attempts", delivery.getEventId(), properties.webhookMaxAttempts());
            return;
        }
        Duration pause = pauseAfter(delivery.getFailedAttempts() + 1);
        delivery.failed(now.plus(pause));
        log.info(
                "Webhook {} did not get through ({}); next try in {}",
                delivery.getEventId(),
                failure.getMessage(),
                pause);
    }

    /** First retry after webhookFirstRetry, then twice as long each time, never above webhookMaxRetry. */
    private Duration pauseAfter(int failedAttempts) {
        Duration pause = properties.webhookFirstRetry().multipliedBy(1L << Math.min(failedAttempts - 1, 20));
        return pause.compareTo(properties.webhookMaxRetry()) > 0 ? properties.webhookMaxRetry() : pause;
    }
}
