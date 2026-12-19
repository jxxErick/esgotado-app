import { ChangeDetectionStrategy, Component, inject, input, signal } from '@angular/core';
import { FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import { OrganizerApi } from '../services/organizer-api';

/** The booking takes 3 to 20 letters or digits; spaces around are dropped before sending. */
const CODE = /^\s*[A-Za-z0-9]{3,20}\s*$/;
const WHOLE = /^\d+$/;

/**
 * The discount coupons of an event on sale: how many uses each one has had, and a form for a new one. The page asks
 * for the list again whenever the seats move, since a sale or an expired order changes the uses.
 */
@Component({
  selector: 'app-coupon-panel',
  imports: [ReactiveFormsModule, FieldErrorPipe, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="card" aria-labelledby="coupons-title">
      <h2 id="coupons-title">Cupons de desconto</h2>
      <p class="muted">
        O cupom tira uma parte do preço de cada ingresso do pedido, antes da taxa de serviço. Cada
        pedido gasta um uso, e o pedido que não é pago devolve o seu.
      </p>
      @if (coupons.hasValue()) {
        @if (coupons.value().length > 0) {
          <div class="table-scroll">
            <table class="table">
              <thead>
                <tr>
                  <th scope="col">Código</th>
                  <th scope="col" class="number">Desconto</th>
                  <th scope="col" class="number">Usos</th>
                </tr>
              </thead>
              <tbody>
                @for (coupon of coupons.value(); track coupon.code) {
                  <tr>
                    <td>
                      <strong>{{ coupon.code }}</strong>
                    </td>
                    <td class="number">{{ coupon.percentOff }}%</td>
                    <td class="number">{{ coupon.used }} de {{ coupon.maxUses }}</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
        } @else {
          <p class="muted">Nenhum cupom ainda.</p>
        }
      } @else if (coupons.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else {
        <p class="loading">Carregando os cupons…</p>
      }

      <form class="new" [formGroup]="form" (ngSubmit)="create()" novalidate>
        @let codeError = form.controls.code | fieldError;
        <div class="field">
          <label for="new-coupon-code">Código</label>
          <input
            id="new-coupon-code"
            type="text"
            formControlName="code"
            autocomplete="off"
            autocapitalize="characters"
            spellcheck="false"
            maxlength="20"
            [attr.aria-invalid]="codeError ? true : null"
            aria-describedby="new-coupon-code-hint new-coupon-code-error"
          />
          <small id="new-coupon-code-hint">De 3 a 20 letras ou números, sem espaço.</small>
          <p class="error" id="new-coupon-code-error">{{ codeError }}</p>
        </div>
        @let percentError = form.controls.percentOff | fieldError;
        <div class="field">
          <label for="new-coupon-percent">Desconto (%)</label>
          <input
            id="new-coupon-percent"
            type="number"
            inputmode="numeric"
            min="1"
            max="90"
            step="1"
            formControlName="percentOff"
            [attr.aria-invalid]="percentError ? true : null"
            aria-describedby="new-coupon-percent-error"
          />
          <p class="error" id="new-coupon-percent-error">{{ percentError }}</p>
        </div>
        @let usesError = form.controls.maxUses | fieldError;
        <div class="field">
          <label for="new-coupon-uses">Usos</label>
          <input
            id="new-coupon-uses"
            type="number"
            inputmode="numeric"
            min="1"
            max="10000"
            step="1"
            formControlName="maxUses"
            [attr.aria-invalid]="usesError ? true : null"
            aria-describedby="new-coupon-uses-error"
          />
          <p class="error" id="new-coupon-uses-error">{{ usesError }}</p>
        </div>
        <div class="actions">
          <button type="submit" class="button" [disabled]="busy()">
            {{ busy() ? 'Criando…' : 'Criar cupom' }}
          </button>
        </div>
      </form>
      @if (notice(); as notice) {
        <p class="alert alert--success" role="status">{{ notice }}</p>
      }
      <app-problem-alert [problem]="problem()" />
    </section>
  `,
  styles: `
    .new {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 10rem), 1fr));
      gap: 0.75rem;
      align-items: start;
    }

    .new .actions {
      grid-column: 1 / -1;
    }

    #new-coupon-code {
      text-transform: uppercase;
    }
  `,
})
export class CouponPanel {
  readonly eventId = input.required<string>();

  private readonly api = inject(OrganizerApi);

  protected readonly coupons = this.api.coupons(this.eventId);
  protected readonly busy = signal(false);
  protected readonly notice = signal<string | null>(null);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly form = new FormGroup({
    code: new FormControl('', {
      nonNullable: true,
      validators: [Validators.required, Validators.pattern(CODE)],
    }),
    percentOff: new FormControl<number | null>(10, [
      Validators.required,
      Validators.min(1),
      Validators.max(90),
      Validators.pattern(WHOLE),
    ]),
    maxUses: new FormControl<number | null>(100, [
      Validators.required,
      Validators.min(1),
      Validators.max(10000),
      Validators.pattern(WHOLE),
    ]),
  });

  /** The seats moved: an order may have taken or given back a use. */
  reload(): void {
    this.coupons.reload();
  }

  protected async create(): Promise<void> {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) {
      return;
    }
    this.busy.set(true);
    this.notice.set(null);
    this.problem.set(null);
    const { code, percentOff, maxUses } = this.form.getRawValue();
    try {
      const created = await firstValueFrom(
        this.api.createCoupon(this.eventId(), {
          code: code.trim().toUpperCase(),
          percentOff: Number(percentOff),
          maxUses: Number(maxUses),
        }),
      );
      this.coupons.update((coupons) => [...(coupons ?? []), created]);
      this.form.reset({ code: '', percentOff: 10, maxUses: 100 });
      this.notice.set(`Cupom ${created.code} criado.`);
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.busy.set(false);
    }
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
