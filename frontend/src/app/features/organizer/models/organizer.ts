import { EventCategory } from '../../../core/models/event-category';

export type EventStatus = 'DRAFT' | 'PUBLISHED';

/** The catalog refuses venues past this many seats (soldout.catalog.max-seats-per-venue). */
export const MAX_SEATS_PER_VENUE = 5000;

export interface WaitingRoomSettings {
  readonly enabled: boolean;
  readonly batchSize: number;
  readonly intervalSeconds: number;
}

export interface SectorPrice {
  readonly sectorId: string;
  readonly sectorName: string;
  readonly seatCount: number;
  readonly price: number | null;
}

/** An event as its organizer sees it, drafts included (RF27). */
export interface OrganizerEvent {
  readonly id: string;
  readonly title: string;
  readonly description: string | null;
  readonly category: EventCategory;
  readonly startsAt: string;
  readonly status: EventStatus;
  readonly venueId: string;
  readonly venueName: string;
  readonly city: string;
  readonly maxSeatsPerOrder: number;
  readonly waitingRoom: WaitingRoomSettings;
  readonly prices: readonly SectorPrice[];
  readonly publishedAt: string | null;
}

export interface VenueSector {
  readonly id: string;
  readonly name: string;
  readonly rowCount: number;
  readonly seatsPerRow: number;
  readonly seatCount: number;
}

export interface Venue {
  readonly id: string;
  readonly name: string;
  readonly city: string;
  readonly address: string;
  readonly seatCount: number;
  readonly sectors: readonly VenueSector[];
}

export interface NewSector {
  readonly name: string;
  readonly rowCount: number;
  readonly seatsPerRow: number;
}

export interface NewVenue {
  readonly name: string;
  readonly city: string;
  readonly address: string;
  readonly sectors: readonly NewSector[];
}

export interface NewEvent {
  readonly venueId: string;
  readonly title: string;
  readonly description: string | null;
  readonly category: EventCategory;
  readonly startsAt: string;
  readonly maxSeatsPerOrder: number;
  readonly waitingRoom: WaitingRoomSettings;
}

export interface PriceChange {
  readonly sectorId: string;
  readonly price: number;
}
