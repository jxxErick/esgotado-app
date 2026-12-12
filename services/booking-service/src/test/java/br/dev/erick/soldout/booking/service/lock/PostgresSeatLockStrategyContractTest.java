package br.dev.erick.soldout.booking.service.lock;

import br.dev.erick.soldout.booking.IntegrationTest;

@IntegrationTest
class PostgresSeatLockStrategyContractTest extends SeatLockStrategyContract {

    @Override
    protected SeatLockStrategy createStrategy() {
        return new PostgresSeatLockStrategy(seats, clock);
    }
}
