import { DOCUMENT } from '@angular/common';
import { inject } from '@angular/core';

/**
 * Web storage that stays quiet when the browser keeps it off, as in private mode: the site then works without
 * remembering.
 */
export abstract class QuietStorage {
  private readonly storage: Storage | null;

  protected constructor(kind: 'sessionStorage' | 'localStorage') {
    this.storage = storageOf(kind);
  }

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

function storageOf(kind: 'sessionStorage' | 'localStorage'): Storage | null {
  const view = inject(DOCUMENT).defaultView;
  try {
    // Some browsers throw on the property itself when storage is blocked
    return view?.[kind] ?? null;
  } catch {
    return null;
  }
}
