package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.model.TicketClaims;
import java.util.Optional;

/** Reads a QR code back: the claims when the signature holds, empty for anything else (the gate, RF22). */
public interface TicketVerifier {

    Optional<TicketClaims> verify(String code);
}
