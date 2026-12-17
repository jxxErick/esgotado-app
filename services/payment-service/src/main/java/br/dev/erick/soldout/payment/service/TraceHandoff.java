package br.dev.erick.soldout.payment.service;

import io.micrometer.tracing.CurrentTraceContext;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.TraceContext;
import io.micrometer.tracing.Tracer;
import org.springframework.stereotype.Component;

/**
 * Hands the current trace over to work done later, outside the request: an outbox message or a payment keeps the W3C
 * traceparent, and its delivery or the retry of its charge joins the same trace (docs/02-design.md §12).
 */
@Component
public class TraceHandoff {

    private final Tracer tracer;

    public TraceHandoff(Tracer tracer) {
        this.tracer = tracer;
    }

    /** @return the current span as a W3C traceparent, or null outside any trace */
    public String current() {
        Span span = tracer.currentSpan();
        if (span == null || span.isNoop()) {
            return null;
        }
        TraceContext context = span.context();
        String flags = Boolean.TRUE.equals(context.sampled()) ? "01" : "00";
        return "00-" + context.traceId() + "-" + context.spanId() + "-" + flags;
    }

    /**
     * Puts a traceparent kept by {@link #current()} back in scope until closed: the spans started meanwhile join that
     * trace. Without one, the scope stays as it is.
     */
    public CurrentTraceContext.Scope resume(String traceparent) {
        String[] fields = traceparent == null ? new String[0] : traceparent.split("-");
        if (fields.length != 4) {
            return CurrentTraceContext.Scope.NOOP;
        }
        TraceContext context = tracer.traceContextBuilder()
                .traceId(fields[1])
                .spanId(fields[2])
                .sampled("01".equals(fields[3]))
                .build();
        return tracer.currentTraceContext().newScope(context);
    }
}
