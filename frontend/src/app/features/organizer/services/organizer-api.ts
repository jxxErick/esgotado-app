import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { Coupon, NewCoupon } from '../models/coupon';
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

  coupons(eventId: () => string): HttpResourceRef<Coupon[] | undefined> {
    return httpResource<Coupon[]>(
      () => `/api/booking/events/${encodeURIComponent(eventId())}/coupons`,
    );
  }

  createCoupon(eventId: string, coupon: NewCoupon): Observable<Coupon> {
    return this.http.post<Coupon>(
      `/api/booking/events/${encodeURIComponent(eventId)}/coupons`,
      coupon,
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
