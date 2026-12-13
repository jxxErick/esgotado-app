import { Injectable, InjectionToken, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { SeatsChanged } from '../models/seats-changed';

/** Opens a server-sent events connection; tests hand in a fake. */
export const EVENT_SOURCE = new InjectionToken<(url: string) => EventSource>('EVENT_SOURCE', {
  providedIn: 'root',
  factory: () => (url: string) => new EventSource(url),
});

export type LiveSeatsEvent =
  | { readonly kind: 'opened' }
  | { readonly kind: 'changed'; readonly change: SeatsChanged }
  | { readonly kind: 'interrupted' };

/** EventSource.CLOSED: the browser gave up on the stream and will not reconnect by itself. */
const CLOSED = 2;
const RETRY_MS = 3000;

/**
 * The live seat stream of an event (RF08). Every (re)opening is reported: whatever changed while the stream was down
 * is lost, so the caller loads the map again. The browser reconnects by itself after a drop; after an error answer
 * (the gateway with no booking instance alive) it gives up, so this opens a new stream a little later.
 */
@Injectable({ providedIn: 'root' })
export class LiveSeats {
  private readonly openSource = inject(EVENT_SOURCE);

  watch(eventId: string): Observable<LiveSeatsEvent> {
    const url = `/api/booking/events/${encodeURIComponent(eventId)}/seats/stream`;
    return new Observable<LiveSeatsEvent>((subscriber) => {
      let source: EventSource | undefined;
      let retry: ReturnType<typeof setTimeout> | undefined;
      const connect = () => {
        source = this.openSource(url);
        source.onopen = () => subscriber.next({ kind: 'opened' });
        source.onerror = () => {
          subscriber.next({ kind: 'interrupted' });
          if (source?.readyState === CLOSED) {
            source.close();
            retry = setTimeout(connect, RETRY_MS);
          }
        };
        source.addEventListener('seats-changed', (event) => {
          const change = JSON.parse((event as MessageEvent<string>).data) as SeatsChanged;
          subscriber.next({ kind: 'changed', change });
        });
      };
      connect();
      return () => {
        clearTimeout(retry);
        source?.close();
      };
    });
  }
}
