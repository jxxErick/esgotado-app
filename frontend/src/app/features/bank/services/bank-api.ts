import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { Charge } from '../models/charge';

/** The simulated bank's app: it reads and pays a Pix charge, nothing else (docs/02-design.md §8). */
@Injectable({ providedIn: 'root' })
export class BankApi {
  private readonly http = inject(HttpClient);

  charge(chargeId: () => string): HttpResourceRef<Charge | undefined> {
    return httpResource<Charge>(() => `/api/psp/charges/${encodeURIComponent(chargeId())}`);
  }

  pay(chargeId: string): Observable<Charge> {
    return this.http.post<Charge>(`/api/psp/charges/${encodeURIComponent(chargeId)}/pay`, null);
  }
}
