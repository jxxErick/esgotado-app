package br.dev.erick.soldout.booking.model;

import java.util.UUID;

/** What a ticket's QR code states, under the signature: which ticket, for which event (docs/02-design.md §7.4). */
public record TicketClaims(UUID ticketId, UUID eventId) {}
