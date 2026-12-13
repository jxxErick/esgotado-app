import { CurrencyPipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  input,
  signal,
  untracked,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Router, RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { Countdown } from '../../../core/components/countdown';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { PAYMENT_METHOD_LABELS, PaymentMethod } from '../../../core/models/payment-method';
import { TICKET_TYPE_LABELS, TicketType } from '../../../core/models/ticket-type';
import { HeldSeat, Hold, TicketOption } from '../models/hold';
import { CheckoutApi } from '../services/checkout-api';

const ENDED_MESSAGES: Readonly<Record<string, string>> = {
  RELEASED: 'Você soltou esses assentos.',
  EXPIRED: 'O tempo da reserva acabou e os assentos voltaram à venda.',
  CONVERTED: 'Essa reserva já virou um pedido.',
};

/** Inteira or meia for each seat and Pix or card, while the hold's minutes run (RF12). */
@Component({
  selector: 'app-checkout-page',
  imports: [CurrencyPipe, RouterLink, Countdown, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (hold.error(); as error) {
      <section class="page">
        <app-problem-alert [problem]="problemOf(error)" />
        <div class="actions"><a class="button" routerLink="/">Voltar para a vitrine</a></div>
      </section>
    } @else if (hold.hasValue()) {
      @let current = hold.value();
      @if (current.status !== 'ACTIVE' || timeIsUp()) {
        <section class="page">
          <header class="page-header">
            <h1>Reserva encerrada</h1>
            <p>{{ endedMessage(current) }}</p>
          </header>
          <div class="actions">
            @if (current.status === 'CONVERTED') {
              <a class="button button--primary" routerLink="/pedidos">Ver meus pedidos</a>
            } @else {
              <a class="button button--primary" [routerLink]="['/eventos', current.eventId]">
                Escolher assentos de novo
              </a>
            }
          </div>
        </section>
      } @else {
        <form class="page" (submit)="$event.preventDefault(); placeOrder(current)">
          <header class="page-header">
            <p class="eyebrow">Pagamento</p>
            <h1>Finalize seu pedido</h1>
            <p class="alert alert--info">
              <span>
                Seus assentos ficam guardados por mais
                <app-countdown [until]="current.expiresAt" (expired)="timeIsUp.set(true)" />.
              </span>
            </p>
          </header>

          <section class="card" aria-labelledby="tickets-title">
            <h2 id="tickets-title">Ingressos</h2>
            @for (seat of current.seats; track seat.seatId) {
              <fieldset class="field">
                <legend>
                  {{ seat.sectorName }} · fileira {{ seat.row }}, assento {{ seat.number }}
                </legend>
                <div class="options">
                  @for (option of seat.options; track option.type) {
                    <label class="choice">
                      <input
                        type="radio"
                        [name]="'type-' + seat.seatId"
                        [checked]="typeOf(seat) === option.type"
                        (change)="choose(seat, option.type)"
                      />
                      <span>{{ ticketTypeLabels[option.type] }}</span>
                      <strong class="amount">{{ option.total | currency }}</strong>
                    </label>
                  }
                </div>
              </fieldset>
            }
            <p class="muted small">
              Meia-entrada: leve um documento que comprove o direito; a portaria confere na entrada.
            </p>
          </section>

          <fieldset class="card field">
            <legend><h2>Forma de pagamento</h2></legend>
            <div class="options">
              @for (method of methods; track method) {
                <label class="choice">
                  <input
                    type="radio"
                    name="payment-method"
                    [checked]="method === paymentMethod()"
                    (change)="paymentMethod.set(method)"
                  />
                  <span>{{ paymentMethodLabels[method] }}</span>
                </label>
              }
            </div>
            <p class="muted small">
              @if (paymentMethod() === 'PIX') {
                O Pix aparece na próxima tela, com QR e copia e cola.
              } @else {
                O cartão é simulado: o banco responde em instantes.
              }
            </p>
          </fieldset>

          <section class="card summary" aria-labelledby="summary-title">
            <h2 id="summary-title">Resumo</h2>
            <dl>
              <div>
                <dt>Ingressos</dt>
                <dd>{{ summary().tickets | currency }}</dd>
              </div>
              <div>
                <dt>Taxa de serviço</dt>
                <dd>{{ summary().fees | currency }}</dd>
              </div>
              <div class="grand">
                <dt>Total</dt>
                <dd>{{ summary().total | currency }}</dd>
              </div>
            </dl>
          </section>

          <app-problem-alert [problem]="problem()" />
          <div class="actions">
            <button type="submit" class="button button--primary" [disabled]="busy() !== null">
              {{ busy() === 'order' ? 'Fechando o pedido…' : 'Fechar pedido' }}
            </button>
            <button
              type="button"
              class="button button--ghost"
              [disabled]="busy() !== null"
              (click)="release(current)"
            >
              Soltar assentos
            </button>
          </div>
        </form>
      }
    } @else {
      <p class="loading">Carregando a reserva…</p>
    }
  `,
  styles: `
    .options {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 12rem), 1fr));
      gap: 0.5rem;
    }

    .amount {
      margin-left: auto;
      font-variant-numeric: tabular-nums;
    }

    legend h2 {
      margin-bottom: 0.5rem;
    }

    .small {
      font-size: 0.85rem;
    }

    dl {
      display: grid;
      gap: 0.4rem;
      margin: 0;
    }

    dl div {
      display: flex;
      justify-content: space-between;
    }

    dd {
      margin: 0;
      font-variant-numeric: tabular-nums;
    }

    .grand {
      padding-top: 0.5rem;
      border-top: 1px solid var(--color-border);
      font-size: 1.2rem;
      font-weight: 800;
    }
  `,
})
export class CheckoutPage {
  readonly holdId = input.required<string>();

  private readonly api = inject(CheckoutApi);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly hold = this.api.hold(this.holdId);
  protected readonly choices = signal<Readonly<Record<string, TicketType>>>({});
  protected readonly paymentMethod = signal<PaymentMethod>('PIX');
  protected readonly timeIsUp = signal(false);
  protected readonly busy = signal<'order' | 'release' | null>(null);
  protected readonly problem = signal<ApiProblem | null>(null);

  protected readonly methods: readonly PaymentMethod[] = ['PIX', 'CARD'];
  protected readonly paymentMethodLabels = PAYMENT_METHOD_LABELS;
  protected readonly ticketTypeLabels = TICKET_TYPE_LABELS;

  /** Sums of the options chosen, as the booking priced them; the order charges exactly this. */
  protected readonly summary = computed(() => {
    const seats = this.hold.hasValue() ? this.hold.value().seats : [];
    const chosen = seats.map((seat) => this.optionOf(seat));
    return {
      tickets: sum(chosen.map((option) => option?.unitPrice ?? 0)),
      fees: sum(chosen.map((option) => option?.serviceFee ?? 0)),
      total: sum(chosen.map((option) => option?.total ?? 0)),
    };
  });

  constructor() {
    // One order per hold: a hold that already has one goes straight to it
    effect(() => {
      const holdId = this.holdId();
      untracked(() => this.goToExistingOrder(holdId));
    });
  }

  protected typeOf(seat: HeldSeat): TicketType {
    return this.choices()[seat.seatId] ?? 'FULL';
  }

  protected choose(seat: HeldSeat, type: TicketType): void {
    this.choices.update((choices) => ({ ...choices, [seat.seatId]: type }));
  }

  protected async placeOrder(hold: Hold): Promise<void> {
    if (this.busy()) {
      return;
    }
    this.busy.set('order');
    this.problem.set(null);
    try {
      const order = await firstValueFrom(
        this.api.placeOrder({
          holdId: hold.holdId,
          tickets: hold.seats.map((seat) => ({ seatId: seat.seatId, type: this.typeOf(seat) })),
          paymentMethod: this.paymentMethod(),
        }),
      );
      await this.router.navigate(['/pedidos', order.orderId], { replaceUrl: true });
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.busy.set(null);
    }
  }

  protected async release(hold: Hold): Promise<void> {
    if (this.busy()) {
      return;
    }
    this.busy.set('release');
    this.problem.set(null);
    try {
      await firstValueFrom(this.api.release(hold.holdId));
      await this.router.navigate(['/eventos', hold.eventId], { replaceUrl: true });
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.busy.set(null);
    }
  }

  protected endedMessage(hold: Hold): string {
    return ENDED_MESSAGES[hold.status] ?? ENDED_MESSAGES['EXPIRED'];
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }

  private optionOf(seat: HeldSeat): TicketOption | undefined {
    const type = this.typeOf(seat);
    return seat.options.find((option) => option.type === type);
  }

  private goToExistingOrder(holdId: string): void {
    this.api
      .myOrders()
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (orders) => {
          const order = orders.find((placed) => placed.holdId === holdId);
          if (order) {
            void this.router.navigate(['/pedidos', order.orderId], { replaceUrl: true });
          }
        },
        // Without the list the form still works: the order of a hold comes back from the POST
        error: () => undefined,
      });
  }
}

function sum(values: readonly number[]): number {
  // In cents, so the totals do not pick up float noise
  return values.reduce((total, value) => total + Math.round(value * 100), 0) / 100;
}
