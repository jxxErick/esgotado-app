package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.Venue;
import java.util.List;
import java.util.UUID;

public record VenueResponse(
        UUID id, String name, String city, String address, int seatCount, List<SectorResponse> sectors) {

    public static VenueResponse from(Venue venue) {
        return new VenueResponse(
                venue.getId(),
                venue.getName(),
                venue.getCity(),
                venue.getAddress(),
                venue.seatCount(),
                venue.getSectors().stream().map(SectorResponse::from).toList());
    }
}
