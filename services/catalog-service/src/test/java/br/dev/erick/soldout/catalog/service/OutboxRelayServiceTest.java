package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.client.MessageBrokerClient;
import br.dev.erick.soldout.catalog.config.MessagingProperties;
import br.dev.erick.soldout.catalog.exception.MessageDeliveryException;
import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import java.time.Duration;
import java.util.List;
import java.util.concurrent.TimeoutException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Captor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Limit;

@ExtendWith(MockitoExtension.class)
class OutboxRelayServiceTest {

    @Mock
    private OutboxMessageRepository repository;

    @Mock
    private MessageBrokerClient brokerClient;

    @Captor
    private ArgumentCaptor<Limit> batchLimit;

    private OutboxRelayService relay;

    @BeforeEach
    void setUp() {
        MessagingProperties properties = new MessagingProperties(
                3, 1, Duration.ofMillis(200), 100, Duration.ofSeconds(15), Duration.ofDays(7), "0 30 3 * * *");
        relay = new OutboxRelayService(repository, brokerClient, properties, CLOCK);
    }

    @Test
    void leavesTheWorkToTheInstanceHoldingTheLock() {
        when(repository.tryRelayLock(anyLong())).thenReturn(false);

        assertThat(relay.relayPending()).isZero();

        verify(repository, never()).findPending(any());
        verifyNoInteractions(brokerClient);
    }

    @Test
    void deliversPendingMessagesInOrderAndMarksThemPublished() {
        OutboxMessage first = message("first");
        OutboxMessage second = message("second");
        when(repository.tryRelayLock(anyLong())).thenReturn(true);
        when(repository.findPending(any())).thenReturn(List.of(first, second));

        assertThat(relay.relayPending()).isEqualTo(2);

        verify(repository).findPending(batchLimit.capture());
        assertThat(batchLimit.getValue().max()).isEqualTo(100);
        verify(brokerClient).deliver(List.of(first, second));
        assertThat(first.getPublishedAt()).isEqualTo(NOW);
        assertThat(second.getPublishedAt()).isEqualTo(NOW);
    }

    @Test
    void keepsMessagesPendingWhileTheBrokerIsDown() {
        OutboxMessage pending = message("pending");
        when(repository.tryRelayLock(anyLong())).thenReturn(true);
        when(repository.findPending(any())).thenReturn(List.of(pending));
        doThrow(new MessageDeliveryException("Kafka did not confirm 1 messages", new TimeoutException()))
                .doNothing()
                .when(brokerClient)
                .deliver(List.of(pending));

        assertThat(relay.relayPending()).isZero();
        assertThat(pending.isPublished()).isFalse();

        assertThat(relay.relayPending()).isEqualTo(1);
        assertThat(pending.isPublished()).isTrue();
    }

    @Test
    void sendsNothingWhenNothingIsPending() {
        when(repository.tryRelayLock(anyLong())).thenReturn(true);
        when(repository.findPending(any())).thenReturn(List.of());

        assertThat(relay.relayPending()).isZero();

        verifyNoInteractions(brokerClient);
    }

    private static OutboxMessage message(String key) {
        return new OutboxMessage("catalog.events", key, "EventPublished", "{}", null, NOW);
    }
}
