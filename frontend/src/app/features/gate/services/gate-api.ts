import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { CheckIn, GateEvent } from '../models/check-in';

@Injectable({ providedIn: 'root' })
export class GateApi {
  private readonly http = inject(HttpClient);

  /** The shows the gate can work: the one going on and the next ones. */
  events(): HttpResourceRef<GateEvent[] | undefined> {
    return httpResource<GateEvent[]>(() => '/api/booking/check-ins/events');
  }

  checkIn(eventId: string, gate: string, code: string): Observable<CheckIn> {
    return this.http.post<CheckIn>('/api/booking/check-ins', { eventId, gate, code });
  }
}
