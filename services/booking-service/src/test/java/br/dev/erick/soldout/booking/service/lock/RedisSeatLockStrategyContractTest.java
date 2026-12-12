package br.dev.erick.soldout.booking.service.lock;

import br.dev.erick.soldout.booking.IntegrationTest;

@IntegrationTest
class RedisSeatLockStrategyContractTest extends SeatLockStrategyContract {

    @Override
    protected SeatLockStrategy createStrategy() {
        return new RedisSeatLockStrategy(new PostgresSeatLockStrategy(seats, clock), seatLocks, clock);
    }
}
