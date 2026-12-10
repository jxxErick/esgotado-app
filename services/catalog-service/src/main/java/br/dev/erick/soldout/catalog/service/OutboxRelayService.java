package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.client.MessageBrokerClient;
import br.dev.erick.soldout.catalog.config.MessagingProperties;
import br.dev.erick.soldout.catalog.exception.MessageDeliveryException;
import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Limit;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Takes pending outbox messages to the broker, oldest first, and marks them sent. A crash between sending and marking
 * sends them again: consumers drop the repeats by message-id. This is the one transaction that waits on the network,
 * on purpose: the advisory lock it holds is what keeps a single relay, and so the order.
 */
@Service
public class OutboxRelayService {

    private static final Logger log = LoggerFactory.getLogger(OutboxRelayService.class);

    /** Any number works, as long as every instance of the service uses the same one. */
    private static final long RELAY_LOCK = 7_401_100_001L;

    private final OutboxMessageRepository repository;
    private final MessageBrokerClient brokerClient;
    private final MessagingProperties properties;
    private final Clock clock;
    private volatile boolean failing;

    public OutboxRelayService(
            OutboxMessageRepository repository,
            MessageBrokerClient brokerClient,
            MessagingProperties properties,
            Clock clock) {
        this.repository = repository;
        this.brokerClient = brokerClient;
        this.properties = properties;
        this.clock = clock;
    }

    /** @return how many messages were sent in this round */
    @Scheduled(fixedDelayString = "${soldout.messaging.relay-interval}")
    @Transactional
    public int relayPending() {
        if (!repository.tryRelayLock(RELAY_LOCK)) {
            return 0;
        }
        List<OutboxMessage> pending = repository.findPending(Limit.of(properties.relayBatchSize()));
        if (pending.isEmpty()) {
            return 0;
        }
        try {
            brokerClient.deliver(pending);
        } catch (MessageDeliveryException exception) {
            reportFailure(exception);
            return 0;
        }
        Instant now = clock.instant();
        pending.forEach(message -> message.markPublished(now));
        reportRecovery();
        return pending.size();
    }

    /** One warning per outage, not one every 200 ms. */
    private void reportFailure(MessageDeliveryException exception) {
        if (!failing) {
            log.warn("Outbox relay paused: {}", exception.getMessage());
        }
        failing = true;
    }

    private void reportRecovery() {
        if (failing) {
            log.info("Outbox relay delivering again");
        }
        failing = false;
    }
}
