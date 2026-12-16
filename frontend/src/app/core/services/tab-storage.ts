import { Injectable } from '@angular/core';
import { QuietStorage } from './quiet-storage';

/** This tab's storage (sessionStorage): what one visit carries from page to page, gone with the tab. */
@Injectable({ providedIn: 'root' })
export class TabStorage extends QuietStorage {
  constructor() {
    super('sessionStorage');
  }
}
