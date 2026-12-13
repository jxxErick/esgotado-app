import { CurrencyPipe, DecimalPipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, effect, input, output } from '@angular/core';
import { FormArray, FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import { PriceChange, SectorPrice } from '../models/organizer';

/** One price per sector, all saved together while the event is a draft (RF27). */
@Component({
  selector: 'app-price-form',
  imports: [CurrencyPipe, DecimalPipe, ReactiveFormsModule, FieldErrorPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <form class="card" [formGroup]="form" (ngSubmit)="submit()" novalidate>
      <h2>Preços</h2>
      <p class="muted">
        A inteira de cada setor. A meia sai pela metade e a taxa de serviço entra no pagamento.
      </p>
      <div formArrayName="prices" class="prices">
        @for (control of form.controls.prices.controls; track control; let index = $index) {
          @let sector = prices()[index];
          @let error = control | fieldError;
          <div class="field price">
            <label [for]="'price-' + sector.sectorId">
              {{ sector.sectorName }}
              <span class="muted">({{ sector.seatCount | number }} lugares)</span>
            </label>
            <div class="input">
              <span aria-hidden="true">R$</span>
              <input
                [id]="'price-' + sector.sectorId"
                type="number"
                inputmode="decimal"
                min="1"
                max="100000"
                step="0.01"
                [formControlName]="index"
                [attr.aria-invalid]="error ? true : null"
                [attr.aria-describedby]="'price-error-' + sector.sectorId"
              />
            </div>
            <p class="error" [id]="'price-error-' + sector.sectorId">{{ error }}</p>
            @if (sector.price !== null) {
              <p class="muted small">Salvo: {{ sector.price | currency }}</p>
            }
          </div>
        }
      </div>
      <div class="actions">
        <button type="submit" class="button" [disabled]="busy()">
          {{ busy() ? 'Salvando…' : 'Salvar preços' }}
        </button>
      </div>
    </form>
  `,
  styles: `
    .input {
      display: flex;
      align-items: center;
      gap: 0.5rem;
    }

    .input input {
      max-width: 12rem;
    }

    .prices {
      display: grid;
      gap: 0.25rem;
    }

    .small {
      font-size: 0.85rem;
    }
  `,
})
export class PriceForm {
  readonly prices = input.required<readonly SectorPrice[]>();
  readonly busy = input(false);
  readonly saved = output<PriceChange[]>();

  protected readonly form = new FormGroup({
    prices: new FormArray<FormControl<number | null>>([]),
  });

  constructor() {
    // The saved list fills the form again each time it comes back from the API; the sectors stay the same
    effect(() => {
      const prices = this.prices();
      const controls = this.form.controls.prices;
      if (controls.length === prices.length) {
        controls.reset(prices.map((sector) => sector.price));
        return;
      }
      controls.clear();
      prices.forEach((sector) =>
        controls.push(
          new FormControl<number | null>(sector.price, [
            Validators.required,
            Validators.min(1),
            Validators.max(100000),
          ]),
        ),
      );
    });
  }

  protected submit(): void {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) {
      return;
    }
    const prices = this.prices();
    this.saved.emit(
      this.form.controls.prices.controls.map((control, index) => ({
        sectorId: prices[index].sectorId,
        price: Math.round(Number(control.value) * 100) / 100,
      })),
    );
  }
}
