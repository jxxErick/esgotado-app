import { Injectable, inject } from '@angular/core';
import { TabStorage } from '../../../core/services/tab-storage';
import { QueuePass } from '../models/waiting-room';

const PASS_KEY = 'soldout.queue-pass.';

/** The pass the waiting room gave this tab for an event, kept until it runs out (RF25). */
@Injectable({ providedIn: 'root' })
export class QueuePassMemory {
  private readonly storage = inject(TabStorage);

  remember(eventId: string, pass: QueuePass): void {
    this.storage.write(PASS_KEY + eventId, JSON.stringify(pass));
  }

  /** The pass while it still works; one that ran out is forgotten on the way. */
  passOf(eventId: string): QueuePass | null {
    const saved = this.storage.read(PASS_KEY + eventId);
    const pass = saved ? parse(saved) : null;
    if (pass && Date.parse(pass.expiresAt) > Date.now()) {
      return pass;
    }
    this.forget(eventId);
    return null;
  }

  forget(eventId: string): void {
    this.storage.remove(PASS_KEY + eventId);
  }
}

function parse(saved: string): QueuePass | null {
  try {
    const value: unknown = JSON.parse(saved);
    if (typeof value !== 'object' || value === null) {
      return null;
    }
    const { pass, expiresAt } = value as Record<string, unknown>;
    return typeof pass === 'string' && typeof expiresAt === 'string' ? { pass, expiresAt } : null;
  } catch {
    return null;
  }
}
