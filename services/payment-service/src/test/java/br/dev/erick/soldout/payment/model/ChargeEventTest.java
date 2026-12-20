package br.dev.erick.soldout.payment.model;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ChargeEventTest {

    @Test
    void readsTheBanksTypesAndNothingElse() {
        assertThat(ChargeEvent.of("charge.paid")).contains(ChargeEvent.PAID);
        assertThat(ChargeEvent.of("charge.cancelled")).contains(ChargeEvent.CANCELLED);
        assertThat(ChargeEvent.of("charge.refunded")).contains(ChargeEvent.REFUNDED);
        assertThat(ChargeEvent.of("charge.canceled")).isEmpty();
        assertThat(ChargeEvent.of("CHARGE.PAID")).isEmpty();
    }

    @Test
    void everyEventReadsBackFromItsOwnCode() {
        for (ChargeEvent event : ChargeEvent.values()) {
            assertThat(ChargeEvent.of(event.code())).contains(event);
        }
        assertThat(ChargeEvent.DECLINED.code()).isEqualTo("charge.declined");
    }
}
