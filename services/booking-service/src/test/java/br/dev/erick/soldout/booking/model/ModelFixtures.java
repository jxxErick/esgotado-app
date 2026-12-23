package br.dev.erick.soldout.booking.model;

import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.config.WaitingRoomProperties;
import java.math.BigDecimal;
import java.net.URI;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.springframework.test.util.ReflectionTestUtils;

/** A sale of a small arena: Pista with seats A1–A3 at R$ 180 and Camarote with B1–B2 at R$ 450. */
public final class ModelFixtures {

    public static final Instant NOW = Instant.parse("2026-12-10T15:00:00Z");
    public static final Clock CLOCK = Clock.fixed(NOW, ZoneOffset.UTC);
    public static final Duration HOLD_DURATION = Duration.ofMinutes(10);

    /** The waiting room of the tests: 15-minute passes signed with a test key. */
    public static final WaitingRoomProperties WAITING_ROOM = new WaitingRoomProperties(
            "test-queue-pass-secret-at-least-32-chars", Duration.ofMinutes(15), Duration.ofSeconds(1));

    /** The ticket e-mails of the tests: tried again after 30 s, 1 min, 2 min... up to 1 h, 12 times in all. */
    public static final TicketEmailProperties TICKET_EMAIL = new TicketEmailProperties(
            "Esgotado <ingressos@esgotado.example>",
            URI.create("https://esgotado.example"),
            ZoneId.of("America/Sao_Paulo"),
            Duration.ofSeconds(2),
            20,
            Duration.ofMinutes(5),
            Duration.ofSeconds(30),
            Duration.ofHours(1),
            12);

    public static final UUID EVENT_ID = UUID.fromString("e0000000-0000-4000-8000-000000000001");
    public static final UUID ORGANIZER = UUID.fromString("6b1f3c2a-0000-4000-8000-000000000001");
    public static final UUID CUSTOMER = UUID.fromString("c0000000-0000-4000-8000-000000000001");
    public static final Buyer BUYER = new Buyer(CUSTOMER, "cliente@example.com");
    public static final UUID OTHER_CUSTOMER = UUID.fromString("c0000000-0000-4000-8000-000000000002");

    public static final UUID PISTA = UUID.fromString("50000000-0000-4000-8000-000000000001");
    public static final UUID CAMAROTE = UUID.fromString("50000000-0000-4000-8000-000000000002");

    public static final UUID A1 = UUID.fromString("5ea70000-0000-4000-8000-0000000000a1");
    public static final UUID A2 = UUID.fromString("5ea70000-0000-4000-8000-0000000000a2");
    public static final UUID A3 = UUID.fromString("5ea70000-0000-4000-8000-0000000000a3");
    public static final UUID B1 = UUID.fromString("5ea70000-0000-4000-8000-0000000000b1");
    public static final UUID B2 = UUID.fromString("5ea70000-0000-4000-8000-0000000000b2");

    private ModelFixtures() {}

    /** On sale, with the show 100 days away and up to 4 seats per order. */
    public static EventSale sale() {
        return new EventSale(
                EVENT_ID,
                ORGANIZER,
                "Banda X — Turnê 2027",
                "Arena Centro",
                "São Paulo",
                NOW.plus(Duration.ofDays(100)),
                4,
                false,
                50,
                10);
    }

    /** The same sale with a virtual queue that lets 2 customers in every 10 seconds. */
    public static EventSale saleWithWaitingRoom() {
        return new EventSale(
                EVENT_ID,
                ORGANIZER,
                "Banda X — Turnê 2027",
                "Arena Centro",
                "São Paulo",
                NOW.plus(Duration.ofDays(100)),
                4,
                true,
                2,
                10);
    }

    public static EventSeat pistaSeat(UUID seatId, int number) {
        return seat(seatId, PISTA, "Pista", "A", number, "180.00", number - 1);
    }

    public static EventSeat camaroteSeat(UUID seatId, int number) {
        return seat(seatId, CAMAROTE, "Camarote", "B", number, "450.00", 2 + number);
    }

    public static EventSeat seat(
            UUID seatId, UUID sectorId, String sectorName, String row, int number, String price, int position) {
        EventSeat seat = new EventSeat(
                EVENT_ID, seatId, sectorId, sectorName, row, number, new BigDecimal(price), position, NOW);
        ReflectionTestUtils.setField(seat, "id", UUID.randomUUID());
        return seat;
    }

    public static EventSeat heldBy(EventSeat seat, UUID holdId) {
        ReflectionTestUtils.setField(seat, "status", SeatStatus.HELD);
        ReflectionTestUtils.setField(seat, "holdId", holdId);
        return seat;
    }

    public static Hold activeHold(UUID customerId) {
        return withId(Hold.start(EVENT_ID, customerId, "key-1", NOW, NOW.plus(HOLD_DURATION)));
    }

    /** Started a while ago; its time ran out a minute ago. */
    public static Hold overdueHold(UUID customerId) {
        return withId(Hold.start(
                EVENT_ID, customerId, "key-0", NOW.minus(HOLD_DURATION).minusSeconds(60), NOW.minusSeconds(60)));
    }

    /** A1 as inteira (180 + 18 fee) and A2 as meia (90 + 9 fee), paid by Pix: R$ 297 in all. */
    public static CustomerOrder pendingOrder(Hold hold) {
        return pendingOrder(hold, null);
    }

    /** The same order, placed with a coupon; the prices stay the fixture's. */
    public static CustomerOrder pendingOrder(Hold hold, String couponCode) {
        List<PricedSeat> seats = List.of(
                new PricedSeat(
                        pistaSeat(A1, 1),
                        TicketType.FULL,
                        new PriceBreakdown(new BigDecimal("180.00"), new BigDecimal("18.00"))),
                new PricedSeat(
                        pistaSeat(A2, 2),
                        TicketType.HALF,
                        new PriceBreakdown(new BigDecimal("90.00"), new BigDecimal("9.00"))));
        CustomerOrder order = CustomerOrder.place(hold, PaymentMethod.PIX, seats, couponCode, BUYER.ticketEmail(), NOW);
        ReflectionTestUtils.setField(order, "id", UUID.randomUUID());
        return order;
    }

    /** The ticket of the order's seat at {@code index}, carrying the code the test signed for it. */
    public static Ticket ticket(UUID ticketId, CustomerOrder order, int index, String code) {
        return Ticket.issue(ticketId, order, order.getItems().get(index), code, NOW);
    }

    /** What the gate's conditional UPDATE leaves on a ticket. */
    public static Ticket checkedIn(Ticket ticket, Instant at, String gate) {
        ReflectionTestUtils.setField(ticket, "status", TicketStatus.USED);
        ReflectionTestUtils.setField(ticket, "checkedInAt", at);
        ReflectionTestUtils.setField(ticket, "checkedInGate", gate);
        return ticket;
    }

    public static Hold withId(Hold hold) {
        ReflectionTestUtils.setField(hold, "id", UUID.randomUUID());
        return hold;
    }
}
