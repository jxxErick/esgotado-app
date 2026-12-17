package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.model.CheckInResult;
import br.dev.erick.soldout.booking.model.OrderStatus;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicLong;
import org.springframework.stereotype.Component;

/**
 * The sales in numbers, for the Grafana dashboard (docs/02-design.md §12): holds created and refused, orders by status,
 * people in the waiting rooms and check-ins at the gate. Each instance counts what it did; the dashboard adds them up.
 */
@Component
public class BookingMetrics {

    private static final String HOLDS = "soldout.holds";
    private static final String ORDERS = "soldout.orders";
    private static final String CHECKINS = "soldout.checkins";

    private final MeterRegistry registry;
    private final AtomicLong peopleWaiting = new AtomicLong();

    public BookingMetrics(MeterRegistry registry) {
        this.registry = registry;
        // Every series starts at zero: a counter born with its first event would hide that event from the dashboard
        registry.counter(HOLDS, "result", "created");
        registry.counter(HOLDS, "result", "refused");
        for (OrderStatus status : OrderStatus.values()) {
            registry.counter(ORDERS, "status", tag(status));
        }
        for (CheckInResult result : CheckInResult.values()) {
            registry.counter(CHECKINS, "result", tag(result));
        }
        Gauge.builder("soldout.waiting_room.size", peopleWaiting, AtomicLong::get)
                .description("People in line across the waiting rooms")
                .register(registry);
    }

    public void holdCreated() {
        registry.counter(HOLDS, "result", "created").increment();
    }

    /** Someone else got one of the seats first. */
    public void holdRefused() {
        registry.counter(HOLDS, "result", "refused").increment();
    }

    public void orderMovedTo(OrderStatus status) {
        registry.counter(ORDERS, "status", tag(status)).increment();
    }

    public void checkedIn(CheckInResult result) {
        registry.counter(CHECKINS, "result", tag(result)).increment();
    }

    /** Both instances let people in, so both report the same line: the dashboard takes the larger. */
    public void peopleWaiting(long people) {
        peopleWaiting.set(people);
    }

    private static String tag(Enum<?> value) {
        return value.name().toLowerCase(Locale.ROOT);
    }
}
