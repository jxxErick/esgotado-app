export type QueueState = 'WAITING' | 'ADMITTED';

/** Where the customer stands in an event's waiting room: in line, or let in with the pass (RF24, RF25). */
export interface WaitingRoomStatus {
  readonly eventId: string;
  readonly state: QueueState;
  /** Place in line, from 1, while waiting. */
  readonly position: number | null;
  readonly estimatedWaitSeconds: number | null;
  /** When to ask again: just after the next batch goes in. */
  readonly retryAfterSeconds: number | null;
  /** What a hold of this event sends in X-Queue-Pass, once let in (RF26). */
  readonly pass: string | null;
  readonly passExpiresAt: string | null;
}

/** The pass this tab keeps for an event until it runs out. */
export interface QueuePass {
  readonly pass: string;
  readonly expiresAt: string;
}
