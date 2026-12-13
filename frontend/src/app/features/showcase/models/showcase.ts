import { EventCategory } from '../../../core/models/event-category';

/** An event of the showcase, as the catalog lists it (RF05). */
export interface ShowcaseEvent {
  readonly id: string;
  readonly title: string;
  readonly category: EventCategory;
  readonly startsAt: string;
  readonly venueName: string;
  readonly city: string;
  readonly priceFrom: number | null;
  readonly waitingRoomEnabled: boolean;
}

export interface ShowcaseResult {
  readonly events: readonly ShowcaseEvent[];
  readonly page: number;
  readonly size: number;
  readonly totalEvents: number;
  readonly totalPages: number;
}

/** What the visitor searched for; the page starts at 0, as the API counts. */
export interface ShowcaseQuery {
  readonly text: string;
  readonly category: EventCategory | '';
  readonly city: string;
  readonly page: number;
}
