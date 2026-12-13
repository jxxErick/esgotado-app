import { DOCUMENT } from '@angular/common';
import { Injectable, inject } from '@angular/core';
import { SeatPick } from '../models/seat-map';

const HOLD_KEY = 'soldout.hold.';
const PICKS_KEY = 'soldout.picks.';

/**
 * Remembers, in this tab only, the hold made for an event (to draw its seats as "meu" when the customer comes back)
 * and the seats chosen before going to the login (to choose them again on return).
 */
@Injectable({ providedIn: 'root' })
export class SelectionMemory {
  private readonly storage = inject(DOCUMENT).defaultView?.sessionStorage ?? null;

  rememberHold(eventId: string, holdId: string): void {
    this.write(HOLD_KEY + eventId, holdId);
  }

  holdOf(eventId: string): string | null {
    return this.read(HOLD_KEY + eventId);
  }

  forgetHold(eventId: string): void {
    this.remove(HOLD_KEY + eventId);
  }

  rememberPicks(eventId: string, picks: readonly SeatPick[]): void {
    this.write(PICKS_KEY + eventId, JSON.stringify(picks));
  }

  /** The picks saved before the login, once: reading them forgets them. */
  takePicks(eventId: string): SeatPick[] {
    const saved = this.read(PICKS_KEY + eventId);
    this.remove(PICKS_KEY + eventId);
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

  // Storage may be off (private mode): the site works without remembering
  private read(key: string): string | null {
    try {
      return this.storage?.getItem(key) ?? null;
    } catch {
      return null;
    }
  }

  private write(key: string, value: string): void {
    try {
      this.storage?.setItem(key, value);
    } catch {
      // nothing to remember with
    }
  }

  private remove(key: string): void {
    try {
      this.storage?.removeItem(key);
    } catch {
      // nothing to forget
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
