import { CurrencyPipe, DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { ORDER_STATUS } from '../models/order';
import { OrdersApi } from '../services/orders-api';

@Component({
  selector: 'app-orders-page',
  imports: [CurrencyPipe, DatePipe, RouterLink, ProblemAlert, PluralPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <h1>Meus pedidos</h1>
      </header>
      @if (orders.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else if (orders.hasValue()) {
        @if (orders.value().length === 0) {
          <p class="empty">Você ainda não fez nenhum pedido. <a routerLink="/">Ver a vitrine</a></p>
        } @else {
          <ul class="list">
            @for (order of orders.value(); track order.orderId) {
              <li class="card">
                <div class="actions">
                  <span [class]="'badge badge--' + status[order.status].tone">{{
                    status[order.status].label
                  }}</span>
                  <span class="muted">feito em {{ order.createdAt | date: 'short' }}</span>
                </div>
                <h2>
                  <a [routerLink]="['/pedidos', order.orderId]">{{ order.eventTitle }}</a>
                </h2>
                <p class="muted">
                  {{ order.startsAt | date: "d 'de' MMMM 'de' y 'às' HH:mm" }} ·
                  {{ order.items.length | plural: 'ingresso' : 'ingressos' }} ·
                  {{ order.totalAmount | currency }}
                </p>
              </li>
            }
          </ul>
        }
      } @else {
        <p class="loading">Carregando os pedidos…</p>
      }
    </section>
  `,
  styles: `
    .list {
      display: grid;
      gap: 0.75rem;
      margin: 0;
      padding: 0;
      list-style: none;
    }

    h2 a {
      color: var(--color-text);
    }
  `,
})
export class OrdersPage {
  protected readonly orders = inject(OrdersApi).mine();
  protected readonly status = ORDER_STATUS;

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
