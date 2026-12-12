package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.model.TicketClaims;

/** Turns a ticket's claims into the signed code its QR carries (docs/02-design.md §7.4). */
public interface TicketSigner {

    String sign(TicketClaims claims);
}
