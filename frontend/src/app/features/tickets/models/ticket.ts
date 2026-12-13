import { TicketType } from '../../../core/models/ticket-type';

export type TicketStatus = 'VALID' | 'USED';

/** A ticket with its signed code, which the QR carries to the gate (RF21, RF22). */
export interface Ticket {
  readonly ticketId: string;
  readonly orderId: string;
  readonly eventId: string;
  readonly eventTitle: string;
  readonly venueName: string;
  readonly city: string;
  readonly startsAt: string;
  readonly sectorName: string;
  readonly row: string;
  readonly number: number;
  readonly ticketType: TicketType;
  readonly code: string;
  readonly status: TicketStatus;
  readonly checkedInAt: string | null;
}

/** The tickets of one event, shown together. */
export interface EventTickets {
  readonly eventId: string;
  readonly eventTitle: string;
  readonly venueName: string;
  readonly city: string;
  readonly startsAt: string;
  readonly tickets: readonly Ticket[];
}

/** Groups the tickets by event, the next event first. */
export function byEvent(tickets: readonly Ticket[]): EventTickets[] {
  const groups = new Map<string, Ticket[]>();
  tickets.forEach((ticket) => {
    const group = groups.get(ticket.eventId) ?? [];
    group.push(ticket);
    groups.set(ticket.eventId, group);
  });
  return [...groups.values()]
    .map(([first, ...rest]) => ({
      eventId: first.eventId,
      eventTitle: first.eventTitle,
      venueName: first.venueName,
      city: first.city,
      startsAt: first.startsAt,
      tickets: [first, ...rest],
    }))
    .sort((a, b) => Date.parse(a.startsAt) - Date.parse(b.startsAt));
}
