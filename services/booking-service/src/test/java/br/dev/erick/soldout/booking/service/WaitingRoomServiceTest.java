package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.WAITING_ROOM;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static br.dev.erick.soldout.booking.model.ModelFixtures.saleWithWaitingRoom;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatNoException;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.WaitingRoomResponse;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.QueueSpot;
import br.dev.erick.soldout.booking.model.QueueState;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.WaitingRoomRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

class WaitingRoomServiceTest {

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final WaitingRoomRepository waitingRoom = mock(WaitingRoomRepository.class);
    private final QueuePassService passes = new QueuePassService(WAITING_ROOM);
    private final WaitingRoomService service = new WaitingRoomService(sales, waitingRoom, passes, WAITING_ROOM, CLOCK);

    /** Lets 2 customers in every 10 seconds. */
    private final EventSale sale = saleWithWaitingRoom();

    @BeforeEach
    void onSaleWithAWaitingRoom() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale));
    }

    @Test
    void joiningTellsThePlaceAndAboutHowLongUntilTheCustomersBatch() {
        when(waitingRoom.join(sale, CUSTOMER, NOW)).thenReturn(QueueSpot.inLine(5, Duration.ofMillis(3_200)));

        WaitingRoomResponse response = service.join(EVENT_ID, CUSTOMER);

        // The next batch goes in 3.2 s plus up to a tick of the job; place 5 is two batches after that one, so the
        // screen asks again one batch later, halfway there
        assertThat(response)
                .isEqualTo(WaitingRoomResponse.waiting(EVENT_ID, 5, Duration.ofSeconds(25), Duration.ofSeconds(15)));
    }

    @Test
    void theScreenAsksLessOftenFarBackButNeverAfterItsOwnBatch() {
        for (int position = 1; position <= 20; position++) {
            when(waitingRoom.spotOf(EVENT_ID, CUSTOMER, NOW))
                    .thenReturn(QueueSpot.inLine(position, Duration.ofMillis(3_200)));

            WaitingRoomResponse response = service.status(EVENT_ID, CUSTOMER);

            // Batches of 2 every 10 s, the next one in 4.2 s: places 1 to 4 ask right after it, 5 to 8 one batch
            // later, and from place 13 on every half minute
            long batchesAhead = (position - 1) / 2;
            assertThat(response.retryAfterSeconds()).isEqualTo(Math.min(30, 5 + 10 * (batchesAhead / 2)));
            assertThat(response.retryAfterSeconds()).isLessThanOrEqualTo(response.estimatedWaitSeconds());
        }
    }

    @Test
    void theFirstInAQuietRoomHearsBackAfterOneTick() {
        when(waitingRoom.join(sale, CUSTOMER, NOW)).thenReturn(QueueSpot.inLine(1, Duration.ZERO));

        WaitingRoomResponse response = service.join(EVENT_ID, CUSTOMER);

        assertThat(response.estimatedWaitSeconds()).isEqualTo(1);
        assertThat(response.retryAfterSeconds()).isEqualTo(1);
    }

    @Test
    void farBackInASlowLineTheScreenStillHearsEveryHalfMinute() {
        EventSale slow = saleWithWaitingRoom();
        ReflectionTestUtils.setField(slow, "admissionBatchSize", 100);
        ReflectionTestUtils.setField(slow, "admissionIntervalSeconds", 120);
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(slow));
        when(waitingRoom.spotOf(EVENT_ID, CUSTOMER, NOW)).thenReturn(QueueSpot.inLine(450, Duration.ofSeconds(90)));

        WaitingRoomResponse response = service.status(EVENT_ID, CUSTOMER);

        assertThat(response.estimatedWaitSeconds()).isEqualTo(91 + 4 * 120);
        assertThat(response.retryAfterSeconds()).isEqualTo(30);
    }

    @Test
    void aCustomerLetInGetsAPassThatHoldsSeatsOfThisEvent() {
        Instant expires = NOW.plus(Duration.ofMinutes(15));
        when(waitingRoom.spotOf(EVENT_ID, CUSTOMER, NOW)).thenReturn(QueueSpot.admitted(expires));

        WaitingRoomResponse response = service.status(EVENT_ID, CUSTOMER);

        assertThat(response.state()).isEqualTo(QueueState.ADMITTED);
        assertThat(response.passExpiresAt()).isEqualTo(expires);
        assertThat(response.position()).isNull();
        assertThatNoException().isThrownBy(() -> passes.check(response.pass(), EVENT_ID, CUSTOMER, NOW));
    }

    @Test
    void askingWithoutAPlaceInLineSendsTheScreenBackToJoin() {
        when(waitingRoom.spotOf(EVENT_ID, CUSTOMER, NOW)).thenReturn(QueueSpot.outside(Duration.ZERO));

        assertThatThrownBy(() -> service.status(EVENT_ID, CUSTOMER))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Você não está na fila deste evento.");
    }

    @Test
    void onlyEventsStillOnSaleWithAWaitingRoomHaveALine() {
        UUID unknown = UUID.randomUUID();
        EventSale noLine = sale();
        ReflectionTestUtils.setField(noLine, "id", UUID.randomUUID());
        when(sales.findById(noLine.getId())).thenReturn(Optional.of(noLine));
        ReflectionTestUtils.setField(sale, "startsAt", NOW);

        assertThatThrownBy(() -> service.join(unknown, CUSTOMER))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
        assertThatThrownBy(() -> service.join(noLine.getId(), CUSTOMER))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Este evento não tem fila: é só escolher os assentos no mapa.");
        assertThatThrownBy(() -> service.join(EVENT_ID, CUSTOMER))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("As vendas deste evento já terminaram.");
        verifyNoInteractions(waitingRoom);
    }
}
