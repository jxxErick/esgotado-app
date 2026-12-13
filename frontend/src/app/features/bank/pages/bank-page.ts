import { CurrencyPipe, DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, inject, input, signal } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { Charge } from '../models/charge';
import { BankApi } from '../services/bank-api';

/**
 * The "bank's app" of the demo (RF13): it stands for the customer's phone, so it looks like another app and has no
 * store bar. Paying here makes the simulated bank call the store's webhook, as a real Pix would.
 */
@Component({
  selector: 'app-bank-page',
  imports: [CurrencyPipe, DatePipe, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="screen">
      <section class="phone" aria-labelledby="bank-title">
        <header>
          <p class="bank-name">Banco Simulado</p>
          <p class="demo">Ambiente de demonstração · nenhum dinheiro de verdade</p>
        </header>

        @if (charge.error(); as error) {
          <app-problem-alert [problem]="problemOf(error)" />
        } @else if (charge.hasValue()) {
          @let current = charge.value();
          <h1 id="bank-title">Pagar com Pix</h1>
          <dl>
            <div>
              <dt>Para</dt>
              <dd>{{ current.merchantName }}</dd>
            </div>
            <div>
              <dt>Valor</dt>
              <dd class="amount">{{ current.amount | currency }}</dd>
            </div>
            @if (current.expiresAt) {
              <div>
                <dt>Vence</dt>
                <dd>{{ current.expiresAt | date: 'short' }}</dd>
              </div>
            }
          </dl>

          @switch (current.status) {
            @case ('PENDING') {
              <app-problem-alert [problem]="problem()" />
              <button type="button" class="pay" [disabled]="paying()" (click)="pay(current)">
                {{ paying() ? 'Enviando o Pix…' : 'Pagar ' + (current.amount | currency) }}
              </button>
            }
            @case ('PAID') {
              <p class="done" role="status">
                <strong>Pix enviado!</strong>
                Pago em {{ current.paidAt | date: 'short' }}. Pode voltar para a loja: o pedido
                confirma sozinho.
              </p>
            }
            @case ('REFUNDED') {
              <p class="info" role="status">Esse pagamento foi devolvido para você.</p>
            }
            @case ('CANCELLED') {
              <p class="info" role="status">A loja cancelou essa cobrança.</p>
            }
            @case ('EXPIRED') {
              <p class="info" role="status">Essa cobrança venceu.</p>
            }
            @case ('DECLINED') {
              <p class="info" role="status">Essa cobrança foi recusada.</p>
            }
          }
        } @else {
          <p class="waiting">Abrindo a cobrança…</p>
        }
      </section>
    </div>
  `,
  styles: `
    .screen {
      display: grid;
      place-items: center;
      min-height: 100vh;
      padding: 1.5rem 1rem;
      background: linear-gradient(160deg, #0f3d3e, #072426);
    }

    .phone {
      /* Another app, in light colors: the store's alerts inside it follow these */
      --color-text: #10201f;
      --color-muted: #52615f;
      --color-surface: #fdeef0;
      --color-border: #e8c9ce;
      --color-danger: #c62f45;

      display: grid;
      gap: 1.25rem;
      width: min(100%, 24rem);
      padding: 1.5rem;
      border-radius: 1.5rem;
      background: #f7faf9;
      color: var(--color-text);
      box-shadow: 0 1.5rem 3rem rgb(0 0 0 / 35%);
      color-scheme: light;
    }

    header {
      display: grid;
      gap: 0.15rem;
    }

    .bank-name {
      color: #0f6b5c;
      font-size: 1.2rem;
      font-weight: 800;
    }

    .demo {
      color: #52615f;
      font-size: 0.8rem;
    }

    h1 {
      font-size: 1.5rem;
    }

    dl {
      display: grid;
      gap: 0.6rem;
      margin: 0;
    }

    dl div {
      display: flex;
      justify-content: space-between;
      gap: 1rem;
    }

    dt {
      color: #52615f;
    }

    dd {
      margin: 0;
      font-weight: 600;
      text-align: right;
    }

    .amount {
      font-size: 1.4rem;
      font-weight: 800;
    }

    .pay {
      padding: 0.9rem;
      border: 0;
      border-radius: 0.9rem;
      background: #0f6b5c;
      color: #fff;
      font: inherit;
      font-size: 1.05rem;
      font-weight: 700;
      cursor: pointer;
    }

    .pay:disabled {
      opacity: 0.7;
      cursor: progress;
    }

    .pay:focus-visible {
      outline: 3px solid #f2b84b;
      outline-offset: 2px;
    }

    .done,
    .info,
    .waiting {
      padding: 0.9rem;
      border-radius: 0.9rem;
      background: #e3f1ee;
    }

    .done strong {
      display: block;
      color: #0f6b5c;
      font-size: 1.1rem;
    }
  `,
})
export class BankPage {
  readonly chargeId = input.required<string>();

  private readonly api = inject(BankApi);

  protected readonly charge = this.api.charge(this.chargeId);
  protected readonly paying = signal(false);
  protected readonly problem = signal<ApiProblem | null>(null);

  protected async pay(charge: Charge): Promise<void> {
    if (this.paying()) {
      return;
    }
    this.paying.set(true);
    this.problem.set(null);
    try {
      this.charge.set(await firstValueFrom(this.api.pay(charge.chargeId)));
    } catch (error) {
      const problem = ApiProblem.from(error);
      this.problem.set(problem);
      // Closed in the meantime (paid in another tab, expired): show it as it is now
      if (problem.status === 409) {
        this.charge.reload();
      }
    } finally {
      this.paying.set(false);
    }
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
