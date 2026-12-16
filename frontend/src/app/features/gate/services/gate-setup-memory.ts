import { Injectable, inject } from '@angular/core';
import { DeviceStorage } from '../../../core/services/device-storage';
import { GateSetup } from '../models/check-in';

const KEY = 'soldout.gate-setup';

/** The show and the gate a phone works, kept on the device: tomorrow the staff opens the page and starts reading. */
@Injectable({ providedIn: 'root' })
export class GateSetupMemory {
  private readonly storage = inject(DeviceStorage);

  remember(setup: GateSetup): void {
    this.storage.write(KEY, JSON.stringify(setup));
  }

  recall(): GateSetup | null {
    const saved = this.storage.read(KEY);
    if (!saved) {
      return null;
    }
    try {
      const parsed: unknown = JSON.parse(saved);
      return isSetup(parsed) ? { eventId: parsed.eventId, gate: parsed.gate } : null;
    } catch {
      return null;
    }
  }
}

function isSetup(value: unknown): value is GateSetup {
  if (typeof value !== 'object' || value === null) {
    return false;
  }
  const fields = value as Record<string, unknown>;
  return typeof fields['eventId'] === 'string' && typeof fields['gate'] === 'string';
}
