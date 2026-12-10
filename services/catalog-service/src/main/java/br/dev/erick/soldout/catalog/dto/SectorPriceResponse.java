package br.dev.erick.soldout.catalog.dto;

import java.math.BigDecimal;
import java.util.UUID;

/** A sector of the venue with its price in the event; the price is null until the organizer sets it. */
public record SectorPriceResponse(UUID sectorId, String sectorName, int seatCount, BigDecimal price) {}
