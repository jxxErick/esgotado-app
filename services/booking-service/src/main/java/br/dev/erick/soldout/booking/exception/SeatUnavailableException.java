package br.dev.erick.soldout.booking.exception;

/** Someone held one of the chosen seats first; nothing was held (409, RF09 and RF11). */
public class SeatUnavailableException extends ConflictException {

    public SeatUnavailableException() {
        super("Alguém acabou de segurar um dos assentos escolhidos. Escolha outros.");
    }
}
