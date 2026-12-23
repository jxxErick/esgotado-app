package br.dev.erick.soldout.booking.model;

import java.util.UUID;

/**
 * Who places an order, as the login tells it.
 *
 * @param ticketEmail where the tickets go once the order is paid; null when the account has no confirmed address
 */
public record Buyer(UUID id, String ticketEmail) {}
