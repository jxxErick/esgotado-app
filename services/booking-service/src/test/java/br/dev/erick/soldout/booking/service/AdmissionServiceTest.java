package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.WAITING_ROOM;
import static br.dev.erick.soldout.booking.model.ModelFixtures.saleWithWaitingRoom;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.WaitingRoomRepository;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.QueryTimeoutException;
import org.springframework.test.util.ReflectionTestUtils;

class AdmissionServiceTest {

    private static final Instant PASS_EXPIRES = NOW.plus(Duration.ofMinutes(15));

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final WaitingRoomRepository waitingRoom = mock(WaitingRoomRepository.class);
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final AdmissionService admission =
            new AdmissionService(sales, waitingRoom, new BookingMetrics(registry), WAITING_ROOM, CLOCK);

    private final EventSale first = saleWithWaitingRoom();
    private final EventSale second = saleWithWaitingRoom();

    @BeforeEach
    void twoWaitingRoomsOpen() {
        ReflectionTestUtils.setField(second, "id", UUID.randomUUID());
        when(sales.findByWaitingRoomEnabledTrueAndStartsAtAfter(NOW)).thenReturn(List.of(first, second));
    }

    @Test
    void everyOpenWaitingRoomGetsItsBatchWithFifteenMinutePasses() {
        admission.admitDue();

        verify(waitingRoom).admitNextBatch(first, NOW, PASS_EXPIRES);
        verify(waitingRoom).admitNextBatch(second, NOW, PASS_EXPIRES);
    }

    @Test
    void measuresTheLinesOfAllWaitingRooms() {
        when(waitingRoom.lineLength(first.getId())).thenReturn(120L);
        when(waitingRoom.lineLength(second.getId())).thenReturn(30L);

        admission.admitDue();

        assertThat(registry.get("soldout.waiting_room.size").gauge().value()).isEqualTo(150);
    }

    @Test
    void aRedisFailureOnOneEventDoesNotStopTheOthers() {
        when(waitingRoom.admitNextBatch(eq(first), any(), any())).thenThrow(new QueryTimeoutException("Redis is away"));

        admission.admitDue();

        verify(waitingRoom).admitNextBatch(second, NOW, PASS_EXPIRES);
    }
}
