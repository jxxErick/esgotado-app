package br.dev.erick.soldout.psp;

import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.repository.ChaosSettingsRepository;
import br.dev.erick.soldout.psp.service.ChaosService;
import br.dev.erick.soldout.psp.service.TraceHandoff;
import io.micrometer.tracing.Tracer;
import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.random.RandomGenerator;

/** Values shared by the bank's tests. */
public final class PspFixtures {

    public static final String API_KEY = "test-api-key";
    public static final String WEBHOOK_SECRET = "test-webhook-secret";
    public static final Instant NOW = Instant.parse("2026-12-12T15:00:00Z");

    private PspFixtures() {}

    public static PspProperties properties() {
        return properties(0.0, 12);
    }

    public static PspProperties properties(double cardDeclineRate, int webhookMaxAttempts) {
        return new PspProperties(
                API_KEY,
                "Esgotado Ingressos",
                "Sao Paulo",
                "pix.esgotado.dev/qr/v2",
                Duration.ofMinutes(15),
                Duration.ofSeconds(1),
                cardDeclineRate,
                Duration.ofMillis(250),
                URI.create("http://localhost:8083/webhooks/psp"),
                WEBHOOK_SECRET,
                Duration.ofSeconds(3),
                webhookMaxAttempts,
                Duration.ofSeconds(1),
                Duration.ofSeconds(30));
    }

    /** A bank that behaves. */
    /** Outside any trace, as the tests that do not look at traces run. */
    public static TraceHandoff noTraces() {
        return new TraceHandoff(Tracer.NOOP);
    }

    public static ChaosService calm() {
        return chaos(ChaosSettings.CALM, 0.5);
    }

    /** A bank in this chaos mode whose every draw comes out as the given number. */
    public static ChaosService chaos(ChaosSettings settings, double draw) {
        ChaosSettingsRepository repository = new ChaosSettingsRepository(properties());
        repository.save(settings);
        return new ChaosService(repository, fixedDraw(draw));
    }

    public static RandomGenerator fixedDraw(double draw) {
        return new RandomGenerator() {
            @Override
            public long nextLong() {
                return 0;
            }

            @Override
            public double nextDouble() {
                return draw;
            }
        };
    }
}
