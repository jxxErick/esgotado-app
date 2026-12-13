import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { NewEvent, NewVenue, OrganizerEvent, PriceChange, Venue } from '../models/organizer';
import { SalesReport } from '../models/sales-report';

@Injectable({ providedIn: 'root' })
export class OrganizerApi {
  private readonly http = inject(HttpClient);

  venues(): HttpResourceRef<Venue[] | undefined> {
    return httpResource<Venue[]>(() => '/api/catalog/venues');
  }

  createVenue(venue: NewVenue): Observable<Venue> {
    return this.http.post<Venue>('/api/catalog/venues', venue);
  }

  events(): HttpResourceRef<OrganizerEvent[] | undefined> {
    return httpResource<OrganizerEvent[]>(() => '/api/catalog/events/mine');
  }

  createEvent(event: NewEvent): Observable<OrganizerEvent> {
    return this.http.post<OrganizerEvent>('/api/catalog/events', event);
  }

  /** The whole price list at once; only while the event is a draft. */
  setPrices(eventId: string, prices: readonly PriceChange[]): Observable<OrganizerEvent> {
    return this.http.put<OrganizerEvent>(
      `/api/catalog/events/${encodeURIComponent(eventId)}/prices`,
      {
        prices,
      },
    );
  }

  publish(eventId: string): Observable<OrganizerEvent> {
    return this.http.post<OrganizerEvent>(
      `/api/catalog/events/${encodeURIComponent(eventId)}/publish`,
      null,
    );
  }

  /** Idle while there is no event on sale to ask about. */
  salesReport(eventId: () => string | null): HttpResourceRef<SalesReport | undefined> {
    return httpResource<SalesReport>(() => {
      const id = eventId();
      return id ? `/api/booking/events/${encodeURIComponent(id)}/sales` : undefined;
    });
  }
}
