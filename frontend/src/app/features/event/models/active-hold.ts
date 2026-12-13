export type HoldStatus = 'ACTIVE' | 'CONVERTED' | 'RELEASED' | 'EXPIRED';

/** What the event page needs of a hold: whether it is still on, until when, and which seats it keeps. */
export interface ActiveHold {
  readonly holdId: string;
  readonly eventId: string;
  readonly status: HoldStatus;
  readonly expiresAt: string;
  readonly seats: readonly { readonly seatId: string }[];
}
