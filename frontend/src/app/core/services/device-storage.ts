import { Injectable } from '@angular/core';
import { QuietStorage } from './quiet-storage';

/** This device's storage (localStorage): what a phone should still know tomorrow, like the gate it works. */
@Injectable({ providedIn: 'root' })
export class DeviceStorage extends QuietStorage {
  constructor() {
    super('localStorage');
  }
}
