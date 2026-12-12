package br.dev.erick.soldout.psp.repository;

import br.dev.erick.soldout.psp.model.WebhookDelivery;
import java.time.Instant;
import java.util.List;
import java.util.Queue;
import java.util.concurrent.ConcurrentLinkedQueue;
import org.springframework.stereotype.Repository;

/** Webhooks waiting for delivery, oldest first. */
@Repository
public class WebhookDeliveryRepository {

    private final Queue<WebhookDelivery> deliveries = new ConcurrentLinkedQueue<>();

    public void add(WebhookDelivery delivery) {
        deliveries.add(delivery);
    }

    public List<WebhookDelivery> findDueAt(Instant now) {
        return deliveries.stream().filter(delivery -> delivery.isDueAt(now)).toList();
    }

    public void remove(WebhookDelivery delivery) {
        deliveries.remove(delivery);
    }

    public int count() {
        return deliveries.size();
    }
}
