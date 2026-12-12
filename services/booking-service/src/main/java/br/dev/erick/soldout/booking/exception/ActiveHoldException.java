package br.dev.erick.soldout.booking.exception;

import java.util.UUID;

/** The customer already holds seats for this event (409, RF09); the screen can take them to that hold. */
public class ActiveHoldException extends ConflictException {

    private final UUID holdId;

    public ActiveHoldException(UUID holdId) {
        super("Você já tem assentos seguros neste evento. Solte-os ou feche o pedido antes de escolher outros.");
        this.holdId = holdId;
    }

    public UUID getHoldId() {
        return holdId;
    }
}
