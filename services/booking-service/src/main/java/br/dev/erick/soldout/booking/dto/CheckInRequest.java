package br.dev.erick.soldout.booking.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.UUID;

/**
 * A QR read at a gate: the event the gate works, the gate's name (kept on the ticket) and what the QR says. Any QR fits
 * in {@code code}, so a stranger's one comes back INVALID rather than refused.
 */
public record CheckInRequest(
        @NotNull UUID eventId,
        @NotBlank @Size(max = 40) String gate,
        @NotBlank @Size(max = 4096) String code) {}
