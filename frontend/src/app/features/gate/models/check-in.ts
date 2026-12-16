import { TicketType } from '../../../core/models/ticket-type';

export type CheckInResult = 'VALID' | 'ALREADY_USED' | 'INVALID';

/**
 * The gate's answer to a QR (RF22). A ticket of this event brings its seat; ALREADY_USED brings the first entry;
 * INVALID brings the reason and, for a ticket of another event, that event.
 */
export interface CheckIn {
  readonly result: CheckInResult;
  readonly reason: string | null;
  readonly ticketId: string | null;
  readonly eventId: string | null;
  readonly eventTitle: string | null;
  readonly startsAt: string | null;
  readonly sectorName: string | null;
  readonly row: string | null;
  readonly number: number | null;
  readonly ticketType: TicketType | null;
  readonly checkedInAt: string | null;
  readonly checkedInGate: string | null;
}

/** A show the gate can work. */
export interface GateEvent {
  readonly eventId: string;
  readonly title: string;
  readonly venueName: string;
  readonly city: string;
  readonly startsAt: string;
}

/** What a phone at the gate remembers: which show it checks and the name of its gate. */
export interface GateSetup {
  readonly eventId: string;
  readonly gate: string;
}

/** The booking keeps up to 40 characters of the gate's name on each ticket. */
export const GATE_NAME_MAX_LENGTH = 40;
