package br.dev.erick.soldout.payment.controller;

import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import br.dev.erick.soldout.payment.service.WebhookService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

/**
 * The bank's webhooks. There is no token here: the HMAC signature is the proof (docs/02-design.md §9), and the body is
 * read as raw text because the signature covers its exact bytes. The gateway does not expose this route.
 */
@RestController
public class WebhookController {

    private final WebhookService webhookService;

    public WebhookController(WebhookService webhookService) {
        this.webhookService = webhookService;
    }

    @PostMapping("/webhooks/psp")
    public ResponseEntity<Void> receive(
            @RequestHeader("X-Psp-Event-Id") String eventId,
            @RequestHeader("X-Psp-Timestamp") String timestamp,
            @RequestHeader("X-Psp-Signature") String signature,
            @RequestBody String body) {
        webhookService.receive(new ReceivedWebhook(eventId, timestamp, signature, body));
        return ResponseEntity.noContent().build();
    }
}
