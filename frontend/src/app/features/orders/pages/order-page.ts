import { CurrencyPipe, DatePipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  computed,
  effect,
  inject,
  input,
  signal,
} from '@angular/core';
import { RouterLink } from '@angular/router';
import { Countdown } from '../../../core/components/countdown';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { QrCode } from '../../../core/components/qr-code';
import { ApiProblem } from '../../../core/models/api-problem';
import { PAID_WITH } from '../../../core/models/payment-method';
import { TICKET_TYPE_LABELS } from '../../../core/models/ticket-type';
import { ORDER_STATUS, Order, isWaiting } from '../models/order';
import { Payment } from '../models/payment';
import { OrdersApi } from '../services/orders-api';

/** While the order waits for the bank, the page asks again every 2 seconds: its status is live (RF13). */
const POLL_MS = 2000;

/** The order: the Pix to pay, the bank app to pay it in, and what happened to the payment (RF13, RF15–RF18). */
@Component({
  selector: 'app-order-page',
  imports: [CurrencyPipe, DatePipe, RouterLink, Countdown, ProblemAlert, QrCode],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (orderProblem(); as problem) {
      <section class="page">
        <app-problem-alert [problem]="problem" />
        <div class="actions"><a class="button" routerLink="/pedidos">Meus pedidos</a></div>
      </section>
    } @else if (order.hasValue()) {
      @let current = order.value();
      <article class="page">
        <header class="page-header">
          <h1>{{ current.eventTitle }}</h1>
          <p class="muted when">
            {{ current.startsAt | date: "EEEE, d 'de' MMMM 'de' y 'às' HH:mm" }}
          </p>
          <p>
            <span [class]="'badge badge--' + status[current.status].tone" role="status">
              {{ status[current.status].label }}
            </span>
          </p>
        </header>

        @switch (current.status) {
          @case ('PENDING_PAYMENT') {
            @if (current.paymentMethod === 'PIX') {
              @if (pix(); as pix) {
                <section class="card pix" aria-labelledby="pix-title">
                  <h2 id="pix-title">Pague com Pix</h2>
                  <p>
                    O Pix vence em <app-countdown [until]="current.expiresAt" />. Depois disso os
                    assentos voltam à venda.
                  </p>
                  <app-qr-code [value]="pix.copyPaste" label="QR code do Pix" [size]="220" />
                  <div class="field">
                    <label for="copy-paste">Pix copia e cola</label>
                    <textarea id="copy-paste" readonly rows="3">{{ pix.copyPaste }}</textarea>
                  </div>
                  <div class="actions">
                    <button type="button" class="button" (click)="copy(pix.copyPaste)">
                      {{ copied() ? 'Copiado!' : 'Copiar código' }}
                    </button>
                    <a
                      class="button button--primary"
                      [routerLink]="['/banco', pix.chargeId]"
                      target="_blank"
                    >
                      Pagar no app do banco (simulado)
                    </a>
                  </div>
                  <p class="muted" role="status">
                    Assim que o banco avisar, esta página confirma sozinha.
                  </p>
                </section>
              } @else {
                <p class="card loading" role="status">Gerando o Pix…</p>
              }
            } @else {
              <p class="card loading" role="status">Esperando o banco responder sobre o cartão…</p>
            }
          }
          @case ('CONFIRMED') {
            <div class="alert alert--success" role="status">
              <strong>Pagamento aprovado!</strong>
              <p>
                Seus ingressos já estão em <a routerLink="/ingressos">Meus ingressos</a>, com o QR
                para a entrada.
              </p>
              @if (current.ticketEmail; as address) {
                <p>
                  Eles também vão por e-mail para <strong class="address">{{ address }}</strong>.
                </p>
              }
            </div>
          }
          @case ('CANCELLED') {
            <div class="alert alert--error" role="status">
              <strong>O banco recusou o pagamento.</strong>
              <p>
                Os assentos voltaram à venda.
                <a [routerLink]="['/eventos', current.eventId]">Tentar de novo</a>
              </p>
            </div>
          }
          @case ('EXPIRED') {
            <div class="alert alert--warning" role="status">
              <strong>O prazo para pagar acabou.</strong>
              <p>
                Os assentos voltaram à venda.
                <a [routerLink]="['/eventos', current.eventId]">Escolher de novo</a>
              </p>
            </div>
          }
          @case ('REFUND_PENDING') {
            <div class="alert alert--info" role="status">
              <strong>O pagamento chegou depois do prazo.</strong>
              <p>
                Os assentos já tinham voltado à venda, então o dinheiro está voltando para você.
              </p>
            </div>
          }
          @case ('REFUNDED') {
            <div class="alert alert--info" role="status">
              <strong>Dinheiro devolvido.</strong>
              <p>O pagamento chegou depois do prazo e o estorno já foi feito.</p>
            </div>
          }
        }

        <section class="card" aria-labelledby="items-title">
          <h2 id="items-title">Ingressos do pedido</h2>
          <div class="table-scroll">
            <table class="table">
              <thead>
                <tr>
                  <th scope="col">Assento</th>
                  <th scope="col">Tipo</th>
                  <th scope="col" class="number">Preço</th>
                  <th scope="col" class="number">Taxa</th>
                  <th scope="col" class="number">Total</th>
                </tr>
              </thead>
              <tbody>
                @for (item of current.items; track item.seatId) {
                  <tr>
                    <td>{{ item.sectorName }} · {{ item.row }}{{ item.number }}</td>
                    <td>{{ ticketTypes[item.ticketType] }}</td>
                    <td class="number">{{ item.unitPrice | currency }}</td>
                    <td class="number">{{ item.serviceFee | currency }}</td>
                    <td class="number">{{ item.total | currency }}</td>
                  </tr>
                }
              </tbody>
              <tfoot>
                <tr>
                  <th scope="row" colspan="4">Total pago {{ paidWith[current.paymentMethod] }}</th>
                  <td class="number">
                    <strong>{{ current.totalAmount | currency }}</strong>
                  </td>
                </tr>
              </tfoot>
            </table>
          </div>
          @if (current.couponCode) {
            <p class="muted">
              Preços com o cupom <strong>{{ current.couponCode }}</strong>.
            </p>
          }
        </section>
      </article>
    } @else {
      <p class="loading">Carregando o pedido…</p>
    }
  `,
  styles: `
    .pix {
      justify-items: start;
    }

    .pix .field {
      justify-self: stretch;
    }

    .address {
      overflow-wrap: anywhere;
    }

    textarea {
      font-family: ui-monospace, monospace;
      font-size: 0.85rem;
      word-break: break-all;
    }
  `,
})
export class OrderPage {
  readonly id = input.required<string>();

  private readonly api = inject(OrdersApi);

  protected readonly order = this.api.order(this.id);
  protected readonly payment = this.api.payment(this.id);
  protected readonly copied = signal(false);
  protected readonly status = ORDER_STATUS;
  protected readonly ticketTypes = TICKET_TYPE_LABELS;
  protected readonly paidWith = PAID_WITH;

  /** A missing or foreign order stops the page; a lost answer only waits for the next round. */
  protected readonly orderProblem = computed(() => {
    const error = this.order.error();
    const problem = error ? ApiProblem.from(error) : null;
    return problem && [403, 404].includes(problem.status) ? problem : null;
  });

  protected readonly pix = computed(() => {
    const payment = this.payment.hasValue() ? this.payment.value() : null;
    return payment?.pixCopyPaste && payment.chargeId
      ? { copyPaste: payment.pixCopyPaste, chargeId: payment.chargeId }
      : null;
  });

  constructor() {
    effect((onCleanup) => {
      // Every answer (or error) is a new value here, so each round schedules the next one
      const order = this.order.hasValue() ? this.order.value() : null;
      const payment = this.payment.hasValue() ? this.payment.value() : null;
      const failed = this.order.error() !== undefined;
      this.payment.error();
      const settled = order !== null && !isWaiting(order.status);
      // Nothing to schedule while the first answer is on its way, or once the order is settled
      if (this.orderProblem() || settled || (order === null && !failed)) {
        return;
      }
      const timer = setTimeout(() => this.askAgain(order, payment), POLL_MS);
      onCleanup(() => clearTimeout(timer));
    });
  }

  protected async copy(text: string): Promise<void> {
    try {
      await navigator.clipboard.writeText(text);
      this.copied.set(true);
      setTimeout(() => this.copied.set(false), 2000);
    } catch {
      // Without the clipboard the code is still there to select by hand
      this.copied.set(false);
    }
  }

  private askAgain(order: Order | null, payment: Payment | null): void {
    this.order.reload();
    const paymentSettled = payment !== null && payment.pixCopyPaste !== null;
    if (!paymentSettled && order?.status === 'PENDING_PAYMENT') {
      this.payment.reload();
    }
  }
}
