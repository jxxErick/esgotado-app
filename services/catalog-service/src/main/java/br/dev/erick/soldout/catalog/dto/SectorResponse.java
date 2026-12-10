package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.Sector;
import java.util.UUID;

public record SectorResponse(UUID id, String name, int rowCount, int seatsPerRow, int seatCount) {

    public static SectorResponse from(Sector sector) {
        return new SectorResponse(
                sector.getId(), sector.getName(), sector.getRowCount(), sector.getSeatsPerRow(), sector.seatCount());
    }
}
