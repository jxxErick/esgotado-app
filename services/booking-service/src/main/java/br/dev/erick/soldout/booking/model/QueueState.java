package br.dev.erick.soldout.booking.model;

/** A customer in the waiting room either waits in line or was let in with a pass (RF24, RF25). */
public enum QueueState {
    WAITING,
    ADMITTED
}
