import { SeatStatus } from '../../../core/models/seats-changed';

export interface SeatState {
  readonly seatId: string;
  readonly row: string;
  readonly number: number;
  readonly status: SeatStatus;
}

export interface SectorSeats {
  readonly sectorId: string;
  readonly name: string;
  readonly price: number;
  readonly availableSeats: number;
  readonly seats: readonly SeatState[];
}

/** The seat map of an event on sale, as the booking keeps it (RF07). */
export interface SeatMap {
  readonly eventId: string;
  readonly title: string;
  readonly venueName: string;
  readonly city: string;
  readonly startsAt: string;
  readonly maxSeatsPerOrder: number;
  readonly sectors: readonly SectorSeats[];
}

/** A seat the customer chose, with what the selection shows about it. */
export interface SeatPick {
  readonly seatId: string;
  readonly sectorName: string;
  readonly row: string;
  readonly number: number;
  readonly price: number;
}

/** How the map draws a seat: free, chosen now, held by this customer, held by someone else, or sold. */
export type SeatView = 'available' | 'chosen' | 'mine' | 'held' | 'sold';

export const SEAT_VIEW_WORDS: Readonly<Record<SeatView, string>> = {
  available: 'livre',
  chosen: 'escolhido',
  mine: 'reservado por você',
  held: 'reservado',
  sold: 'vendido',
};
