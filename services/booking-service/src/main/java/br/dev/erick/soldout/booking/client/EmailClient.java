package br.dev.erick.soldout.booking.client;

import br.dev.erick.soldout.booking.exception.EmailDeliveryException;
import br.dev.erick.soldout.booking.model.Email;

/** The way out to the customers' mailboxes. */
public interface EmailClient {

    /** @throws EmailDeliveryException when the mail server did not take it; sending it again later may work */
    void send(Email email);
}
