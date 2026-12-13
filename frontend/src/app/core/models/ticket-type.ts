/** Inteira or meia-entrada; the price rules of the booking decide what each costs (RF12). */
export type TicketType = 'FULL' | 'HALF';

export const TICKET_TYPE_LABELS: Readonly<Record<TicketType, string>> = {
  FULL: 'Inteira',
  HALF: 'Meia',
};
