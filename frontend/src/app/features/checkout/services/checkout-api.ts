import { HttpClient, HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { Hold, PlaceOrderRequest, PlacedOrder } from '../models/hold';

@Injectable({ providedIn: 'root' })
export class CheckoutApi {
  private readonly http = inject(HttpClient);

  hold(holdId: () => string): HttpResourceRef<Hold | undefined> {
    return httpResource<Hold>(() => `/api/booking/holds/${encodeURIComponent(holdId())}`);
  }

  /** The same hold with every option priced with the coupon; asking takes none of its uses. */
  priceWithCoupon(holdId: string, couponCode: string): Observable<Hold> {
    return this.http.get<Hold>(`/api/booking/holds/${encodeURIComponent(holdId)}`, {
      params: { coupon: couponCode },
    });
  }

  /** One order per hold: the same hold again gives back the same order (RF12). */
  placeOrder(request: PlaceOrderRequest): Observable<PlacedOrder> {
    return this.http.post<PlacedOrder>('/api/booking/orders', request);
  }

  myOrders(): Observable<PlacedOrder[]> {
    return this.http.get<PlacedOrder[]>('/api/booking/orders');
  }

  release(holdId: string): Observable<void> {
    return this.http.delete<void>(`/api/booking/holds/${encodeURIComponent(holdId)}`);
  }
}
