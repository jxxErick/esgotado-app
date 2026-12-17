package br.dev.erick.soldout.payment.service;

import io.micrometer.tracing.Tracer;
import io.micrometer.tracing.otel.bridge.OtelCurrentTraceContext;
import io.micrometer.tracing.otel.bridge.OtelTracer;
import io.opentelemetry.context.Context;
import io.opentelemetry.sdk.trace.ReadWriteSpan;
import io.opentelemetry.sdk.trace.ReadableSpan;
import io.opentelemetry.sdk.trace.SdkTracerProvider;
import io.opentelemetry.sdk.trace.SpanProcessor;

/** The OpenTelemetry tracer the services run with, behind Micrometer's API: to check which trace the code works in. */
public final class TestTracing {

    private TestTracing() {}

    public static Tracer tracer() {
        // Without a span processor the SDK hands out a tracer that does nothing
        SdkTracerProvider provider =
                SdkTracerProvider.builder().addSpanProcessor(new KeepNothing()).build();
        return new OtelTracer(provider.get("test"), new OtelCurrentTraceContext(), event -> {});
    }

    private static final class KeepNothing implements SpanProcessor {

        @Override
        public void onStart(Context parentContext, ReadWriteSpan span) {}

        @Override
        public boolean isStartRequired() {
            return false;
        }

        @Override
        public void onEnd(ReadableSpan span) {}

        @Override
        public boolean isEndRequired() {
            return false;
        }
    }
}
