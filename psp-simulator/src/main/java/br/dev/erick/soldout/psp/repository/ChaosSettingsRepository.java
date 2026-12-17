package br.dev.erick.soldout.psp.repository;

import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import java.util.concurrent.atomic.AtomicReference;
import org.springframework.stereotype.Repository;

/**
 * The chaos settings in use. Like the rest of the fake bank they live in memory: a restart brings back a calm bank,
 * declining only the share of cards set in PSP_CARD_DECLINE_RATE.
 */
@Repository
public class ChaosSettingsRepository {

    private final AtomicReference<ChaosSettings> current;

    public ChaosSettingsRepository(PspProperties properties) {
        this.current = new AtomicReference<>(ChaosSettings.declining(properties.cardDeclineRate()));
    }

    public ChaosSettings get() {
        return current.get();
    }

    public void save(ChaosSettings settings) {
        current.set(settings);
    }
}
