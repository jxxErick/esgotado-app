package br.dev.erick.soldout.booking.repository;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

import br.dev.erick.soldout.booking.IntegrationTest;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * The load test's audit (load-tests/audit.sql) on booking's real schema: a sale in every normal state gives no rows,
 * and each way a seat could go to two buyers gives one. Without this, "no rows" after the load test proves nothing.
 */
@IntegrationTest
class SalesAuditQueryTest {

    private static final Path AUDIT = Path.of("../../load-tests/audit.sql");

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void findsNothingWrongInASaleGoingAsItShould() throws IOException {
        Sale sale = new Sale();
        sale.seat("AVAILABLE", null);
        // Seats held, seats waiting for the payment and seats paid for
        sale.seat("HELD", sale.hold("ACTIVE"));
        UUID paying = sale.hold("ACTIVE");
        sale.order(paying, "PENDING_PAYMENT", sale.seat("HELD", paying));
        UUID paid = sale.hold("CONVERTED");
        UUID sold = sale.seat("SOLD", paid);
        sale.ticket(sale.order(paid, "CONFIRMED", sold), sold);
        // An order that expired before its payment still lists the seat it lost, now sold to the buyer above
        sale.order(sale.hold("EXPIRED"), "EXPIRED", sold);
        sale.order(sale.hold("RELEASED"), "REFUNDED", sold);

        assertThat(audit(sale)).isEmpty();
    }

    @Test
    void pointsAtEachSeatThatWentToTwoBuyers() throws IOException {
        Sale sale = new Sale();
        // Paid for, and also in another buyer's order that waits for its payment
        UUID first = sale.hold("CONVERTED");
        UUID twice = sale.seat("SOLD", first);
        UUID confirmed = sale.order(first, "CONFIRMED", twice);
        sale.ticket(confirmed, twice);
        sale.order(sale.hold("ACTIVE"), "PENDING_PAYMENT", twice);
        // A ticket for a seat another buyer holds
        UUID heldByOther = sale.seat("HELD", sale.hold("ACTIVE"));
        sale.ticket(confirmed, heldByOther);
        // Sold without a ticket, and held by a hold that already expired
        UUID noTicket = sale.seat("SOLD", sale.hold("CONVERTED"));
        UUID stuck = sale.seat("HELD", sale.hold("EXPIRED"));

        assertThat(audit(sale))
                .extracting(Finding::problem, Finding::seatId)
                .containsExactlyInAnyOrder(
                        tuple("assento em dois pedidos", twice),
                        tuple("pedido com assento que não é dele", twice),
                        tuple("ingresso de assento que não foi vendido para ele", heldByOther),
                        tuple("assento vendido sem ingresso", noTicket),
                        tuple("assento preso a uma reserva que já acabou", stuck));
    }

    /** What the audit says about this sale's event: it looks at every event, and other tests leave theirs. */
    private List<Finding> audit(Sale sale) throws IOException {
        return jdbc
                .query(
                        Files.readString(AUDIT),
                        (row, number) -> new Finding(
                                row.getString("problem"),
                                row.getObject("event_id", UUID.class),
                                row.getObject("seat_id", UUID.class),
                                row.getString("detail")))
                .stream()
                .filter(finding -> finding.eventId().equals(sale.eventId))
                .toList();
    }

    private record Finding(String problem, UUID eventId, UUID seatId, String detail) {}

    /** An event of its own, with rows written straight to the tables, also the ones the services never write. */
    private final class Sale {

        private final UUID eventId = UUID.randomUUID();
        private final Map<UUID, UUID> customerOfHold = new HashMap<>();
        private final Map<UUID, Integer> numberOfSeat = new HashMap<>();

        Sale() {
            jdbc.update("""
                    insert into event_sale (id, organizer_id, title, venue_name, city, starts_at, max_seats_per_order,
                                            waiting_room_enabled, admission_batch_size, admission_interval_seconds)
                    values (?, ?, 'Auditoria', 'Sala Auditoria', 'Natal', now() + interval '30 days', 4, false, 50, 10)
                    """, eventId, UUID.randomUUID());
        }

        UUID hold(String status) {
            UUID holdId = UUID.randomUUID();
            UUID customerId = UUID.randomUUID();
            jdbc.update("""
                    insert into hold (id, event_id, customer_id, idempotency_key, status, expires_at, created_at,
                                      ended_at, version)
                    values (?, ?, ?, ?, ?, now() + interval '10 minutes', now(),
                            case when ? = 'ACTIVE' then null else now() end, 0)
                    """, holdId, eventId, customerId, UUID.randomUUID().toString(), status, status);
            customerOfHold.put(holdId, customerId);
            return holdId;
        }

        UUID seat(String status, UUID holdId) {
            UUID seatId = UUID.randomUUID();
            int number = numberOfSeat.size() + 1;
            jdbc.update("""
                    insert into event_seat (id, event_id, seat_id, sector_id, sector_name, row_label, number, price,
                                            position, status, hold_id, version, updated_at)
                    values (?, ?, ?, ?, 'Plateia', 'A', ?, 60.00, ?, ?, ?, 0, now())
                    """, UUID.randomUUID(), eventId, seatId, UUID.randomUUID(), number, number, status, holdId);
            numberOfSeat.put(seatId, number);
            return seatId;
        }

        UUID order(UUID holdId, String status, UUID... seatIds) {
            UUID orderId = UUID.randomUUID();
            jdbc.update("""
                    insert into customer_order (id, hold_id, event_id, customer_id, status, payment_method,
                                                total_amount, expires_at, created_at, updated_at, confirmed_at, version)
                    values (?, ?, ?, ?, ?, 'CARD', 66.00, now() + interval '10 minutes', now(), now(),
                            case when ? = 'CONFIRMED' then now() end, 0)
                    """, orderId, holdId, eventId, customerOfHold.get(holdId), status, status);
            for (int position = 0; position < seatIds.length; position++) {
                jdbc.update(
                        """
                        insert into order_item (id, order_id, position, seat_id, sector_name, row_label, number,
                                                ticket_type, unit_price, service_fee)
                        values (?, ?, ?, ?, 'Plateia', 'A', ?, 'FULL', 60.00, 6.00)
                        """,
                        UUID.randomUUID(),
                        orderId,
                        position,
                        seatIds[position],
                        numberOfSeat.get(seatIds[position]));
            }
            return orderId;
        }

        void ticket(UUID orderId, UUID seatId) {
            jdbc.update("""
                    insert into ticket (id, order_id, event_id, customer_id, seat_id, sector_name, row_label, number,
                                        ticket_type, code, status, issued_at, version)
                    values (?, ?, ?, (select customer_id from customer_order where id = ?), ?, 'Plateia', 'A', ?,
                            'FULL', 'not-a-real-code', 'VALID', now(), 0)
                    """, UUID.randomUUID(), orderId, eventId, orderId, seatId, numberOfSeat.get(seatId));
        }
    }
}
