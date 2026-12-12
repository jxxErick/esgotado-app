package br.dev.erick.soldout.booking.client;

import br.dev.erick.soldout.booking.model.OutboxMessage;
import java.util.List;

/** Hands messages to the broker in the given order and returns only once the broker has all of them. */
public interface MessageBrokerClient {

    void deliver(List<OutboxMessage> messages);
}
