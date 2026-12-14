package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The virtual queue of the events that have one (docs/02-design.md §7.5).
 *
 * @param passSecret the HMAC key of the queue pass; every booking instance has the same one, so any of them can check
 *     a pass another one issued
 * @param passDuration how long a customer let in may hold seats before going back to the line (RF25)
 * @param admissionTick pause between two rounds of the admission job; each event still lets a batch in only once per
 *     interval of its own
 */
@Validated
@ConfigurationProperties("soldout.waiting-room")
public record WaitingRoomProperties(
        @NotNull @Size(min = 32) String passSecret,
        @NotNull Duration passDuration,
        @NotNull Duration admissionTick) {}
