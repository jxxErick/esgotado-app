package br.dev.erick.soldout.catalog.model;

import java.time.Instant;

/** What the organizer describes when creating an event. */
public record EventDetails(
        String title,
        String description,
        EventCategory category,
        Instant startsAt,
        int maxSeatsPerOrder,
        WaitingRoom waitingRoom) {}
