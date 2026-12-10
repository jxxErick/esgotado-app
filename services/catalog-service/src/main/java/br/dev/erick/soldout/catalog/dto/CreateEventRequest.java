package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.EventDetails;
import br.dev.erick.soldout.catalog.model.WaitingRoom;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;

/** A new draft. Without waitingRoom, the event sells without a queue. */
public record CreateEventRequest(
        @NotNull UUID venueId,
        @NotBlank @Size(max = 120) String title,
        @Size(max = 2000) String description,
        @NotNull EventCategory category,
        @NotNull Instant startsAt,
        @NotNull @Min(1) @Max(10) Integer maxSeatsPerOrder,
        @Valid WaitingRoomSettings waitingRoom) {

    public EventDetails toDetails() {
        WaitingRoom room = waitingRoom == null ? WaitingRoom.off() : waitingRoom.toWaitingRoom();
        String text = description == null || description.isBlank() ? null : description.strip();
        return new EventDetails(title.strip(), text, category, startsAt, maxSeatsPerOrder, room);
    }
}
