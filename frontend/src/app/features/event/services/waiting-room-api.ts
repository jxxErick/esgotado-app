import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { WaitingRoomStatus } from '../models/waiting-room';

@Injectable({ providedIn: 'root' })
export class WaitingRoomApi {
  private readonly http = inject(HttpClient);

  /** Takes a place in line; joining again keeps it, and someone already let in gets the pass again. */
  join(eventId: string): Observable<WaitingRoomStatus> {
    return this.http.post<WaitingRoomStatus>(`${roomUrl(eventId)}/join`, null);
  }

  /** The place and the estimate, or the pass; 404 once the line no longer knows the customer. */
  status(eventId: string): Observable<WaitingRoomStatus> {
    return this.http.get<WaitingRoomStatus>(roomUrl(eventId));
  }
}

function roomUrl(eventId: string): string {
  return `/api/booking/waiting-room/${encodeURIComponent(eventId)}`;
}
