package br.dev.erick.soldout.psp.model;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Duration;
import org.junit.jupiter.api.Test;

class ChaosSettingsTest {

    @Test
    void anythingButZeroCountsAsChaos() {
        assertThat(ChaosSettings.CALM.isActive()).isFalse();
        assertThat(ChaosSettings.declining(0).isActive()).isFalse();
        assertThat(ChaosSettings.declining(0.01).isActive()).isTrue();
        assertThat(new ChaosSettings(Duration.ZERO, 0, true, Duration.ZERO, 0).isActive())
                .isTrue();
        assertThat(new ChaosSettings(Duration.ofMillis(1), 0, false, Duration.ZERO, 0).isActive())
                .isTrue();
    }

    @Test
    void refusesWhatNoBankCouldDo() {
        assertThatThrownBy(() -> new ChaosSettings(Duration.ofMillis(-1), 0, false, Duration.ZERO, 0))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new ChaosSettings(Duration.ZERO, 1.01, false, Duration.ZERO, 0))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new ChaosSettings(Duration.ZERO, 0, false, Duration.ofSeconds(-1), 0))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new ChaosSettings(Duration.ZERO, 0, false, Duration.ZERO, Double.NaN))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
