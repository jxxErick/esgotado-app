package br.dev.erick.soldout.catalog.service;

/**
 * Sends a business message as part of the current transaction: it leaves only if the change commits, and it leaves
 * even if the broker is down at that moment (docs/02-design.md §6).
 */
public interface MessagePublisher {

    void publish(String topic, String key, Record message);
}
