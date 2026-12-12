package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class SeatMapStreamServiceTest {

    private static final UUID OTHER_EVENT = UUID.randomUUID();
    private static final SeatsChangedMessage A1_HELD = SeatsChangedMessage.of(EVENT_ID, Set.of(A1), SeatStatus.HELD);

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final SeatMapStreamService service = new SeatMapStreamService(sales);

    @BeforeEach
    void bothEventsAreOnSale() {
        when(sales.existsById(EVENT_ID)).thenReturn(true);
        when(sales.existsById(OTHER_EVENT)).thenReturn(true);
    }

    @Test
    void sendsAChangeOnlyToWhoWatchesThatEvent() {
        FakeWatcher watcher = new FakeWatcher();
        FakeWatcher otherEventWatcher = new FakeWatcher();
        service.watch(EVENT_ID, watcher);
        service.watch(OTHER_EVENT, otherEventWatcher);

        service.broadcast(A1_HELD);

        assertThat(watcher.received).containsExactly(A1_HELD);
        assertThat(otherEventWatcher.received).isEmpty();
    }

    @Test
    void stopsSendingToWhoLeft() {
        FakeWatcher watcher = new FakeWatcher();
        service.watch(EVENT_ID, watcher);
        service.unwatch(EVENT_ID, watcher);

        service.broadcast(A1_HELD);

        assertThat(watcher.received).isEmpty();
    }

    @Test
    void dropsAWatcherWhoseConnectionIsGone() {
        FakeWatcher gone = new FakeWatcher();
        gone.connected = false;
        service.watch(EVENT_ID, gone);

        service.broadcast(A1_HELD);
        gone.connected = true;
        service.broadcast(A1_HELD);

        assertThat(gone.received).isEmpty();
    }

    @Test
    void keepAliveDropsDeadConnectionsAndKeepsTheRest() {
        FakeWatcher alive = new FakeWatcher();
        FakeWatcher dead = new FakeWatcher();
        dead.connected = false;
        service.watch(EVENT_ID, alive);
        service.watch(EVENT_ID, dead);

        service.keepAlive();
        dead.connected = true;
        service.broadcast(A1_HELD);

        assertThat(alive.keepAlives).isEqualTo(1);
        assertThat(alive.received).containsExactly(A1_HELD);
        assertThat(dead.received).isEmpty();
    }

    @Test
    void refusesToWatchAnEventNotOnSale() {
        UUID unknown = UUID.randomUUID();

        assertThatThrownBy(() -> service.watch(unknown, new FakeWatcher()))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
    }

    @Test
    void closesEveryStreamOnShutdown() {
        FakeWatcher first = new FakeWatcher();
        FakeWatcher second = new FakeWatcher();
        service.watch(EVENT_ID, first);
        service.watch(OTHER_EVENT, second);

        service.disconnectAll();
        service.broadcast(A1_HELD);

        assertThat(first.closed).isTrue();
        assertThat(second.closed).isTrue();
        assertThat(first.received).isEmpty();
    }

    private static final class FakeWatcher implements SeatMapWatcher {

        private final List<SeatsChangedMessage> received = new ArrayList<>();
        private boolean connected = true;
        private int keepAlives;
        private boolean closed;

        @Override
        public boolean send(SeatsChangedMessage change) {
            if (connected) {
                received.add(change);
            }
            return connected;
        }

        @Override
        public boolean keepAlive() {
            if (connected) {
                keepAlives++;
            }
            return connected;
        }

        @Override
        public void close() {
            closed = true;
        }
    }
}
