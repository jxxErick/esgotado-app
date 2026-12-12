package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.HOLD_DURATION;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.overdueHold;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.Test;

class HoldExpirationServiceTest {

    private final HoldRepository holds = mock(HoldRepository.class);
    private final HoldService holdService = mock(HoldService.class);
    private final BookingProperties properties = new BookingProperties(
            BookingProperties.SeatLock.POSTGRES,
            HOLD_DURATION,
            Duration.ofSeconds(5),
            200,
            Duration.ofMinutes(30),
            Duration.ofSeconds(15),
            new BigDecimal("0.10"));
    private final HoldExpirationService service = new HoldExpirationService(holds, holdService, properties, CLOCK);

    @Test
    void expiresEveryDueHoldOfTheBatch() {
        Hold first = overdueHold(CUSTOMER);
        Hold second = overdueHold(OTHER_CUSTOMER);
        when(holds.lockDue(NOW, 200)).thenReturn(List.of(first, second));

        service.expireDue();

        verify(holdService).expire(first, NOW);
        verify(holdService).expire(second, NOW);
    }

    @Test
    void doesNothingWhenNoHoldIsDue() {
        when(holds.lockDue(any(), anyInt())).thenReturn(List.of());

        service.expireDue();

        verifyNoInteractions(holdService);
    }
}
