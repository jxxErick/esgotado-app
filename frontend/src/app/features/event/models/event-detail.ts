import { EventCategory } from '../../../core/models/event-category';

export interface SectorDetail {
  readonly id: string;
  readonly name: string;
  readonly rowCount: number;
  readonly seatsPerRow: number;
  readonly price: number | null;
}

/** A published event as the catalog tells it: venue, sectors, prices and date (RF05). */
export interface EventDetail {
  readonly id: string;
  readonly title: string;
  readonly description: string | null;
  readonly category: EventCategory;
  readonly startsAt: string;
  readonly venueName: string;
  readonly city: string;
  readonly address: string;
  readonly maxSeatsPerOrder: number;
  readonly waitingRoomEnabled: boolean;
  readonly sectors: readonly SectorDetail[];
}
