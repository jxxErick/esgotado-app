package br.dev.erick.soldout.booking.model;

/** One held seat, the ticket type the customer chose for it and what it costs. */
public record PricedSeat(EventSeat seat, TicketType ticketType, PriceBreakdown price) {}
