package br.dev.erick.soldout.booking.dto;

import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** The seats a customer wants to hold; each event sets its own limit, never above 10 (RF09). */
public record CreateHoldRequest(
        @NotNull UUID eventId, @NotEmpty @Size(max = 10) List<@NotNull UUID> seatIds) {}
