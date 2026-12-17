package br.dev.erick.soldout.booking.service;

import io.micrometer.tracing.Span;
import io.micrometer.tracing.TraceContext;
import io.micrometer.tracing.Tracer;
import org.springframework.stereotype.Component;

/**
 * Hands the current trace over to work done later, outside the request: an outbox message keeps the W3C traceparent,
 * and its delivery joins the same trace (docs/02-design.md §12).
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
}
