package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.OrderItem;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.TicketType;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * An order with the price of each seat; the payment itself is followed in the payment service. {@code couponCode} is
 * null without a coupon, and {@code ticketEmail} when the buyer has no confirmed address to send the tickets to.
 */
public record OrderResponse(
        UUID orderId,
        UUID holdId,
        UUID eventId,
        String eventTitle,
        Instant startsAt,
        OrderStatus status,
        PaymentMethod paymentMethod,
        BigDecimal totalAmount,
        String couponCode,
        String ticketEmail,
        Instant expiresAt,
        Instant createdAt,
        Instant confirmedAt,
        List<Item> items) {

    public static OrderResponse of(CustomerOrder order, EventSale sale) {
        return new OrderResponse(
                order.getId(),
                order.getHoldId(),
                order.getEventId(),
                sale.getTitle(),
                sale.getStartsAt(),
                order.getStatus(),
                order.getPaymentMethod(),
                order.getTotalAmount(),
                order.getCouponCode(),
                order.getTicketEmail(),
                order.getExpiresAt(),
                order.getCreatedAt(),
                order.getConfirmedAt(),
                order.getItems().stream().map(Item::of).toList());
    }

    public record Item(
            UUID seatId,
            String sectorName,
            String row,
            int number,
            TicketType ticketType,
            BigDecimal unitPrice,
            BigDecimal serviceFee,
            BigDecimal total) {

        static Item of(OrderItem item) {
            return new Item(
                    item.getSeatId(),
                    item.getSectorName(),
                    item.getRowLabel(),
                    item.getNumber(),
                    item.getTicketType(),
                    item.getUnitPrice(),
                    item.getServiceFee(),
                    item.total());
        }
    }
}
