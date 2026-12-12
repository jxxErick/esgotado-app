package br.dev.erick.soldout.payment.repository;

import br.dev.erick.soldout.payment.model.WebhookReceipt;
import java.time.Instant;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

public interface WebhookReceiptRepository extends Repository<WebhookReceipt, UUID> {

    /**
     * Records the event and returns 1, or 0 when it was already applied. A second delivery racing the first waits on
     * the primary key until the first commits, then gets 0.
     */
    @Modifying
    @Query(value = """
            insert into webhook_receipt (event_id, charge_id, type, received_at)
            values (:eventId, :chargeId, :type, :now)
            on conflict (event_id) do nothing
            """, nativeQuery = true)
    int markReceived(UUID eventId, String chargeId, String type, Instant now);
}
