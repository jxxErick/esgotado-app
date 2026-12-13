package br.dev.erick.soldout.booking.model;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * How many seats of one sector are in one status: a row of the sales report (RF27). {@code firstPosition} keeps the
 * sectors in the order the catalog published them.
 */
public record SectorSeatCount(
        UUID sectorId, String sectorName, BigDecimal price, int firstPosition, SeatStatus status, long seats) {}
