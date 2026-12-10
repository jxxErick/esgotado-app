package br.dev.erick.soldout.catalog.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

/** The full price list of the event: one price per sector, replacing the previous list. */
public record SetPricesRequest(@NotEmpty @Size(max = 20) List<@Valid @NotNull SectorPriceRequest> prices) {

    public Map<UUID, BigDecimal> toPriceBySector() {
        return prices.stream()
                .collect(Collectors.toMap(
                        SectorPriceRequest::sectorId, SectorPriceRequest::price, (first, second) -> second));
    }
}
