export type SeatStatus = 'AVAILABLE' | 'HELD' | 'SOLD';

export interface SeatChange {
  readonly seatId: string;
  readonly status: SeatStatus;
}

/** What the live map stream sends as seats-changed: the booking's SeatsChanged message (docs/02-design.md §4). */
export interface SeatsChanged {
  readonly eventId: string;
  readonly seats: readonly SeatChange[];
}
