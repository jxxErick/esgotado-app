import { DOCUMENT } from '@angular/common';
import { Injectable, inject } from '@angular/core';

/**
 * This tab's storage (sessionStorage), quiet when the browser keeps it off, as in private mode: the site then works
 * without remembering.
 */
@Injectable({ providedIn: 'root' })
export class TabStorage {
  private readonly storage = inject(DOCUMENT).defaultView?.sessionStorage ?? null;

  read(key: string): string | null {
    try {
      return this.storage?.getItem(key) ?? null;
    } catch {
      return null;
    }
  }

  write(key: string, value: string): void {
    try {
      this.storage?.setItem(key, value);
    } catch {
      // nothing to remember with
    }
  }

  remove(key: string): void {
    try {
      this.storage?.removeItem(key);
    } catch {
      // nothing to forget
    }
  }
}
