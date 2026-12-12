package br.dev.erick.soldout.psp.client;

import br.dev.erick.soldout.psp.model.SignedWebhook;

/** Hands a signed webhook to the merchant; throws WebhookDeliveryException when the merchant does not take it. */
public interface WebhookClient {

    void deliver(SignedWebhook webhook);
}
