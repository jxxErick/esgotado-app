package br.dev.erick.soldout.psp.client;

import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.exception.WebhookDeliveryException;
import br.dev.erick.soldout.psp.model.SignedWebhook;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/** POSTs the webhook to the merchant's URL; anything but a 2xx counts as not delivered. */
@Component
public class HttpWebhookClient implements WebhookClient {

    private final RestClient restClient;
    private final PspProperties properties;

    public HttpWebhookClient(RestClient webhookRestClient, PspProperties properties) {
        this.restClient = webhookRestClient;
        this.properties = properties;
    }

    @Override
    public void deliver(SignedWebhook webhook) {
        try {
            restClient
                    .post()
                    .uri(properties.webhookUrl())
                    .header("X-Psp-Event-Id", webhook.eventId().toString())
                    .header("X-Psp-Timestamp", Long.toString(webhook.timestamp()))
                    .header("X-Psp-Signature", webhook.signature())
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(webhook.body())
                    .retrieve()
                    .toBodilessEntity();
        } catch (RestClientException failure) {
            throw new WebhookDeliveryException("The merchant did not take webhook " + webhook.eventId(), failure);
        }
    }
}
