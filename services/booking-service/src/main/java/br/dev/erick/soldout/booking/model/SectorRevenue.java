package br.dev.erick.soldout.booking.model;

import java.math.BigDecimal;
import java.util.UUID;

/** What the paid orders brought in for one sector: tickets, how many of them meia, and the money (RF27). */
public record SectorRevenue(
        UUID sectorId, long tickets, long halfPriceTickets, BigDecimal ticketRevenue, BigDecimal serviceFees) {

    public static SectorRevenue none(UUID sectorId) {
        return new SectorRevenue(sectorId, 0, 0, BigDecimal.ZERO, BigDecimal.ZERO);
    }
}
