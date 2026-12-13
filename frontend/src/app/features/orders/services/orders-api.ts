import { HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Order } from '../models/order';
import { Payment } from '../models/payment';

@Injectable({ providedIn: 'root' })
export class OrdersApi {
  mine(): HttpResourceRef<Order[] | undefined> {
    return httpResource<Order[]>(() => '/api/booking/orders');
  }

  order(orderId: () => string): HttpResourceRef<Order | undefined> {
    return httpResource<Order>(() => `/api/booking/orders/${encodeURIComponent(orderId())}`);
  }

  /** Not found until the payment service hears of the order, a moment after it is placed. */
  payment(orderId: () => string): HttpResourceRef<Payment | undefined> {
    return httpResource<Payment>(() => `/api/payments/orders/${encodeURIComponent(orderId())}`);
  }
}
