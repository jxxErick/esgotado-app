import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ChaosMode, ChaosSettings } from '../models/chaos';

/** The simulated bank's chaos mode; the gateway lets only an admin through (docs/02-design.md §10). */
@Injectable({ providedIn: 'root' })
export class ChaosApi {
  private readonly http = inject(HttpClient);

  mode(): HttpResourceRef<ChaosMode | undefined> {
    return httpResource<ChaosMode>(() => '/api/psp/chaos');
  }

  change(settings: ChaosSettings): Observable<ChaosMode> {
    return this.http.put<ChaosMode>('/api/psp/chaos', settings);
  }
}
