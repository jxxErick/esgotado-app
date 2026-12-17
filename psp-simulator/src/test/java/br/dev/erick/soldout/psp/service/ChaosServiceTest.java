package br.dev.erick.soldout.psp.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.psp.PspFixtures;
import br.dev.erick.soldout.psp.exception.BankUnavailableException;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.repository.ChaosSettingsRepository;
import java.time.Duration;
import java.util.random.RandomGenerator;
import org.junit.jupiter.api.Test;

class ChaosServiceTest {

    private static final ChaosSettings FAILING_30 = new ChaosSettings(Duration.ZERO, 0.3, false, Duration.ZERO, 0);

    @Test
    void startsCalmDecliningOnlyTheShareOfCardsFromTheConfiguration() {
        ChaosService chaos =
                new ChaosService(new ChaosSettingsRepository(PspFixtures.properties(0.1, 12)), neverDraws());

        assertThat(chaos.current()).isEqualTo(ChaosSettings.declining(0.1));
    }

    @Test
    void aCalmBankLetsEveryCallThroughWithoutDrawing() {
        ChaosSettingsRepository repository = new ChaosSettingsRepository(PspFixtures.properties());
        ChaosService chaos = new ChaosService(repository, neverDraws());

        assertThatCode(chaos::disturbMerchantCall).doesNotThrowAnyException();
        assertThat(chaos.declinesCard()).isFalse();
        assertThat(chaos.current().isActive()).isFalse();
    }

    @Test
    void failsTheCallsWhoseDrawFallsUnderTheErrorRate() {
        assertThatThrownBy(() -> PspFixtures.chaos(FAILING_30, 0.29).disturbMerchantCall())
                .isInstanceOf(BankUnavailableException.class);
        assertThatCode(() -> PspFixtures.chaos(FAILING_30, 0.3).disturbMerchantCall())
                .doesNotThrowAnyException();
    }

    @Test
    void holdsEachMerchantCallForTheLatency() {
        ChaosService chaos =
                PspFixtures.chaos(new ChaosSettings(Duration.ofMillis(120), 0, false, Duration.ZERO, 0), 0.5);

        long start = System.nanoTime();
        chaos.disturbMerchantCall();

        assertThat(Duration.ofNanos(System.nanoTime() - start)).isGreaterThanOrEqualTo(Duration.ofMillis(120));
    }

    @Test
    void declinesTheCardsWhoseDrawFallsUnderTheDeclineRate() {
        assertThat(PspFixtures.chaos(ChaosSettings.declining(0.3), 0.29).declinesCard())
                .isTrue();
        assertThat(PspFixtures.chaos(ChaosSettings.declining(0.3), 0.3).declinesCard())
                .isFalse();
    }

    @Test
    void aNewModeReplacesTheWholeOldOne() {
        ChaosService chaos = PspFixtures.chaos(FAILING_30, 0.5);
        ChaosSettings next = new ChaosSettings(Duration.ofSeconds(2), 0, true, Duration.ofMinutes(1), 0.5);

        assertThat(chaos.change(next)).isEqualTo(next);
        assertThat(chaos.current()).isEqualTo(next);

        chaos.change(ChaosSettings.CALM);
        assertThat(chaos.current().isActive()).isFalse();
    }

    private static RandomGenerator neverDraws() {
        return () -> {
            throw new AssertionError("a calm bank draws nothing");
        };
    }
}
