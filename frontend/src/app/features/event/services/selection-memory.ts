import { Injectable, inject } from '@angular/core';
import { TabStorage } from '../../../core/services/tab-storage';
import { SeatPick } from '../models/seat-map';

const HOLD_KEY = 'soldout.hold.';
const PICKS_KEY = 'soldout.picks.';

/**
 * Remembers, in this tab only, the hold made for an event (to draw its seats as "meu" when the customer comes back)
 * and the seats chosen before going to the login (to choose them again on return).
 */
@Injectable({ providedIn: 'root' })
export class SelectionMemory {
  private readonly storage = inject(TabStorage);

  rememberHold(eventId: string, holdId: string): void {
    this.storage.write(HOLD_KEY + eventId, holdId);
  }

  holdOf(eventId: string): string | null {
    return this.storage.read(HOLD_KEY + eventId);
  }

  forgetHold(eventId: string): void {
    this.storage.remove(HOLD_KEY + eventId);
  }

  rememberPicks(eventId: string, picks: readonly SeatPick[]): void {
    this.storage.write(PICKS_KEY + eventId, JSON.stringify(picks));
  }

  /** The picks saved before the login, once: reading them forgets them. */
  takePicks(eventId: string): SeatPick[] {
    const saved = this.storage.read(PICKS_KEY + eventId);
    this.storage.remove(PICKS_KEY + eventId);
    if (!saved) {
      return [];
    }
    try {
      const parsed: unknown = JSON.parse(saved);
      return Array.isArray(parsed) ? parsed.filter(isSeatPick) : [];
    } catch {
      return [];
    }
  }
}

function isSeatPick(value: unknown): value is SeatPick {
  if (typeof value !== 'object' || value === null) {
    return false;
  }
  const pick = value as Record<string, unknown>;
  return (
    typeof pick['seatId'] === 'string' &&
    typeof pick['sectorName'] === 'string' &&
    typeof pick['row'] === 'string' &&
    typeof pick['number'] === 'number' &&
    typeof pick['price'] === 'number'
  );
}
