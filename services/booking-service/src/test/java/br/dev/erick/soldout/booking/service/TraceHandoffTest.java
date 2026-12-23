package br.dev.erick.soldout.booking.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.micrometer.tracing.CurrentTraceContext;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import org.junit.jupiter.api.Test;

class TraceHandoffTest {

    private final Tracer tracer = TestTracing.tracer();
    private final TraceHandoff traces = new TraceHandoff(tracer);

    @Test
    void outsideAnyTraceThereIsNothingToHandOver() {
        assertThat(traces.current()).isNull();
        assertThat(new TraceHandoff(Tracer.NOOP).current()).isNull();
    }

    @Test
    void aSpanStartedLaterJoinsTheTraceHandedOver() {
        Span request = tracer.nextSpan().name("payment.events process").start();
        String traceparent;
        try (Tracer.SpanInScope scope = tracer.withSpan(request)) {
            traceparent = traces.current();
        } finally {
            request.end();
        }

        Span email;
        try (CurrentTraceContext.Scope scope = traces.resume(traceparent)) {
            email = tracer.nextSpan().name("email").start();
            email.end();
        }

        assertThat(traceparent)
                .isEqualTo("00-" + request.context().traceId() + "-"
                        + request.context().spanId() + "-01");
        assertThat(email.context().traceId()).isEqualTo(request.context().traceId());
        assertThat(email.context().parentId()).isEqualTo(request.context().spanId());
        assertThat(tracer.currentTraceContext().context()).isNull();
    }

    @Test
    void withoutATraceparentTheScopeStaysAsItIs() {
        try (CurrentTraceContext.Scope scope = traces.resume(null)) {
            assertThat(tracer.currentTraceContext().context()).isNull();
        }
        try (CurrentTraceContext.Scope scope = traces.resume("not-a-traceparent")) {
            assertThat(tracer.currentTraceContext().context()).isNull();
        }
    }
}
