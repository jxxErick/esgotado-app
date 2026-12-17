package br.dev.erick.soldout.booking.config;

import io.opentelemetry.api.OpenTelemetry;
import io.opentelemetry.instrumentation.logback.appender.v1_0.OpenTelemetryAppender;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Hands the OpenTelemetry SDK to the OTEL appender of logback-spring.xml: with the observability profile every log
 * line goes to Loki carrying its trace and span (docs/02-design.md §12).
 */
@Configuration
public class LogExportConfig {

    @Bean
    InitializingBean openTelemetryLogAppender(OpenTelemetry openTelemetry) {
        return () -> OpenTelemetryAppender.install(openTelemetry);
    }
}
