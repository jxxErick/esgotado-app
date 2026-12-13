import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ActiveHold } from '../models/active-hold';
import { EventDetail } from '../models/event-detail';
import { SeatMap } from '../models/seat-map';

@Injectable({ providedIn: 'root' })
export class EventApi {
  private readonly http = inject(HttpClient);

  details(eventId: () => string): HttpResourceRef<EventDetail | undefined> {
    return httpResource<EventDetail>(() => `/api/catalog/events/${encodeURIComponent(eventId())}`);
  }

  seatMap(eventId: string): Observable<SeatMap> {
    return this.http.get<SeatMap>(`/api/booking/events/${encodeURIComponent(eventId)}/seats`);
  }

  /** All the seats or none (RF09); the same key gives back the same hold if the answer got lost. */
  hold(
    eventId: string,
    seatIds: readonly string[],
    idempotencyKey: string,
  ): Observable<ActiveHold> {
    return this.http.post<ActiveHold>(
      '/api/booking/holds',
      { eventId, seatIds },
      { headers: { 'Idempotency-Key': idempotencyKey } },
    );
  }

  findHold(holdId: string): Observable<ActiveHold> {
    return this.http.get<ActiveHold>(`/api/booking/holds/${encodeURIComponent(holdId)}`);
  }
}
