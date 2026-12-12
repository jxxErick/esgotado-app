package br.dev.erick.soldout.booking.model;

import java.math.BigDecimal;

/** What the price rules know about one seat of the order: its sector price and the ticket type chosen. */
public record PricingContext(BigDecimal basePrice, TicketType ticketType) {}
