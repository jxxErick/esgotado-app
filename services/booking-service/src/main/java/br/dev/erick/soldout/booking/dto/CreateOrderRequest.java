package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.TicketType;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;

/** Closing the order of a hold: the ticket type of each held seat and how to pay (RF12). */
public record CreateOrderRequest(
        @NotNull UUID holdId,
        @NotEmpty List<@Valid @NotNull TicketChoice> tickets,
        @NotNull PaymentMethod paymentMethod) {

    public CreateOrderRequest {
        tickets = tickets == null ? null : List.copyOf(tickets);
    }

    public record TicketChoice(
            @NotNull UUID seatId, @NotNull TicketType type) {}
}
