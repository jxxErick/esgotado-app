import { DestroyRef, Injectable, inject, signal } from '@angular/core';
import { Subscription } from 'rxjs';
import { ApiProblem } from '../../../core/models/api-problem';
import { SeatChange } from '../../../core/models/seats-changed';
import { LiveSeats } from '../../../core/services/live-seats';
import { SeatMap } from '../models/seat-map';
import { EventApi } from './event-api';

export type Connection = 'connecting' | 'live' | 'reconnecting';

/**
 * The seat map kept current (RF07, RF08). The stream opens before the map loads and what arrives in between is
 * applied on top, so no change slips through the gap; after a reconnection the map loads again, since what changed
 * while the stream was down never arrives. One per page.
 */
@Injectable()
export class LiveSeatMap {
  private readonly api = inject(EventApi);
  private readonly liveSeats = inject(LiveSeats);
  private readonly current = signal<SeatMap | null>(null);

  readonly map = this.current.asReadonly();
  readonly connection = signal<Connection>('connecting');
  readonly problem = signal<ApiProblem | null>(null);

  private stream?: Subscription;
  private loading?: Subscription;
  /** Changes that arrive while the map loads; null when no load is under way. */
  private pending: SeatChange[] | null = null;

  constructor() {
    inject(DestroyRef).onDestroy(() => this.stop());
  }

  watch(eventId: string): void {
    this.stop();
    this.current.set(null);
    this.problem.set(null);
    this.connection.set('connecting');
    this.stream = this.liveSeats.watch(eventId).subscribe((event) => {
      switch (event.kind) {
        case 'opened':
          this.connection.set('live');
          this.load(eventId);
          break;
        case 'changed':
          this.receive(event.change.seats);
          break;
        case 'interrupted':
          this.connection.set('reconnecting');
          break;
      }
    });
  }

  /** Loads the map again by hand, after an error. */
  reload(eventId: string): void {
    this.load(eventId);
  }

  private load(eventId: string): void {
    this.loading?.unsubscribe();
    this.pending = [];
    this.loading = this.api.seatMap(eventId).subscribe({
      next: (map) => {
        const missed = this.pending ?? [];
        this.pending = null;
        this.problem.set(null);
        this.current.set(applyChanges(map, missed));
      },
      error: (error: unknown) => {
        this.pending = null;
        this.problem.set(ApiProblem.from(error));
      },
    });
  }

  private receive(changes: readonly SeatChange[]): void {
    if (this.pending) {
      this.pending.push(...changes);
      return;
    }
    const map = this.current();
    if (map) {
      this.current.set(applyChanges(map, changes));
    }
  }

  private stop(): void {
    this.stream?.unsubscribe();
    this.loading?.unsubscribe();
    this.pending = null;
  }
}

/** The map with the changes applied, in order; sectors with nothing new stay the same objects. */
export function applyChanges(map: SeatMap, changes: readonly SeatChange[]): SeatMap {
  const statusById = new Map(changes.map((change) => [change.seatId, change.status]));
  let changed = false;
  const sectors = map.sectors.map((sector) => {
    const touched = sector.seats.some((seat) => {
      const status = statusById.get(seat.seatId);
      return status !== undefined && status !== seat.status;
    });
    if (!touched) {
      return sector;
    }
    changed = true;
    const seats = sector.seats.map((seat) => {
      const status = statusById.get(seat.seatId);
      return status !== undefined && status !== seat.status ? { ...seat, status } : seat;
    });
    return {
      ...sector,
      seats,
      availableSeats: seats.filter((seat) => seat.status === 'AVAILABLE').length,
    };
  });
  return changed ? { ...map, sectors } : map;
}
