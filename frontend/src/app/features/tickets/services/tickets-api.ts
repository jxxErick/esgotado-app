import { HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Ticket } from '../models/ticket';

@Injectable({ providedIn: 'root' })
export class TicketsApi {
  mine(): HttpResourceRef<Ticket[] | undefined> {
    return httpResource<Ticket[]>(() => '/api/booking/tickets');
  }
}
