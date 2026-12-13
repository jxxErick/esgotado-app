import { DecimalPipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import {
  AbstractControl,
  FormArray,
  FormControl,
  FormGroup,
  ReactiveFormsModule,
  ValidationErrors,
  Validators,
} from '@angular/forms';
import { map, startWith } from 'rxjs';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import { MAX_SEATS_PER_VENUE, NewVenue } from '../models/organizer';

const MAX_SECTORS = 20;

type SectorForm = FormGroup<{
  name: FormControl<string>;
  rowCount: FormControl<number>;
  seatsPerRow: FormControl<number>;
}>;

/** A new venue and its sectors, each a grid of rows and seats; the total stays within the catalog's limit. */
@Component({
  selector: 'app-venue-form',
  imports: [DecimalPipe, ReactiveFormsModule, FieldErrorPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <form class="card" [formGroup]="form" (ngSubmit)="submit()" novalidate>
      <h2>Novo local</h2>
      <div class="columns">
        <div class="field">
          <label for="venue-name">Nome</label>
          @let nameError = form.controls.name | fieldError;
          <input
            id="venue-name"
            formControlName="name"
            maxlength="120"
            [attr.aria-invalid]="nameError ? true : null"
            aria-describedby="venue-name-error"
          />
          <p class="error" id="venue-name-error">{{ nameError }}</p>
        </div>
        <div class="field">
          <label for="venue-city">Cidade</label>
          @let cityError = form.controls.city | fieldError;
          <input
            id="venue-city"
            formControlName="city"
            maxlength="80"
            [attr.aria-invalid]="cityError ? true : null"
            aria-describedby="venue-city-error"
          />
          <p class="error" id="venue-city-error">{{ cityError }}</p>
        </div>
      </div>
      <div class="field">
        <label for="venue-address">Endereço</label>
        @let addressError = form.controls.address | fieldError;
        <input
          id="venue-address"
          formControlName="address"
          maxlength="200"
          [attr.aria-invalid]="addressError ? true : null"
          aria-describedby="venue-address-error"
        />
        <p class="error" id="venue-address-error">{{ addressError }}</p>
      </div>

      <fieldset class="sectors" formArrayName="sectors">
        <legend>Setores</legend>
        <p class="muted small">Cada setor é uma grade: fileiras A, B, C… com assentos numerados.</p>
        @for (sector of form.controls.sectors.controls; track sector; let index = $index) {
          <div class="sector" [formGroupName]="index">
            @let sectorNameError = sector.controls.name | fieldError;
            @let rowsError = sector.controls.rowCount | fieldError;
            @let seatsError = sector.controls.seatsPerRow | fieldError;
            <div class="field grow">
              <label [for]="'sector-name-' + index">Nome do setor</label>
              <input
                [id]="'sector-name-' + index"
                formControlName="name"
                maxlength="60"
                [attr.aria-invalid]="sectorNameError ? true : null"
                [attr.aria-describedby]="'sector-name-error-' + index"
              />
              <p class="error" [id]="'sector-name-error-' + index">{{ sectorNameError }}</p>
            </div>
            <div class="field">
              <label [for]="'sector-rows-' + index">Fileiras</label>
              <input
                [id]="'sector-rows-' + index"
                type="number"
                inputmode="numeric"
                min="1"
                max="100"
                formControlName="rowCount"
                [attr.aria-invalid]="rowsError ? true : null"
                [attr.aria-describedby]="'sector-rows-error-' + index"
              />
              <p class="error" [id]="'sector-rows-error-' + index">{{ rowsError }}</p>
            </div>
            <div class="field">
              <label [for]="'sector-seats-' + index">Assentos por fileira</label>
              <input
                [id]="'sector-seats-' + index"
                type="number"
                inputmode="numeric"
                min="1"
                max="100"
                formControlName="seatsPerRow"
                [attr.aria-invalid]="seatsError ? true : null"
                [attr.aria-describedby]="'sector-seats-error-' + index"
              />
              <p class="error" [id]="'sector-seats-error-' + index">{{ seatsError }}</p>
            </div>
            <button
              type="button"
              class="button button--ghost button--small remove"
              [disabled]="form.controls.sectors.length === 1"
              (click)="removeSector(index)"
              [attr.aria-label]="'Tirar o setor ' + (sector.controls.name.value || index + 1)"
            >
              Tirar
            </button>
          </div>
        }
        <div class="actions">
          <button
            type="button"
            class="button button--small"
            [disabled]="form.controls.sectors.length >= maxSectors"
            (click)="addSector()"
          >
            Adicionar setor
          </button>
        </div>
      </fieldset>

      <p class="total" [class.over]="totalSeats() > maxSeats" role="status">
        Total: <strong>{{ totalSeats() | number }}</strong> de até {{ maxSeats | number }} lugares
      </p>
      @if (form.hasError('seatLimit') && form.touched) {
        <p class="field">
          <span class="error"
            >O local passa de {{ maxSeats | number }} lugares. Diminua algum setor.</span
          >
        </p>
      }

      <div class="actions">
        <button type="submit" class="button button--primary" [disabled]="busy()">
          {{ busy() ? 'Salvando…' : 'Salvar local' }}
        </button>
        @if (cancellable()) {
          <button
            type="button"
            class="button button--ghost"
            [disabled]="busy()"
            (click)="cancelled.emit()"
          >
            Cancelar
          </button>
        }
      </div>
    </form>
  `,
  styles: `
    .columns {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 14rem), 1fr));
      gap: 0 1rem;
    }

    .sectors {
      display: grid;
      gap: 0.75rem;
      margin: 0;
      padding: 0;
      border: 0;
    }

    legend {
      margin-bottom: 0.25rem;
      font-weight: 700;
    }

    .sector {
      display: grid;
      grid-template-columns: minmax(10rem, 2fr) minmax(6rem, 1fr) minmax(6rem, 1fr) auto;
      gap: 0 0.75rem;
      align-items: start;
      padding: 0.75rem;
      border: 1px solid var(--color-border);
      border-radius: var(--radius-small);
    }

    @media (max-width: 40rem) {
      .sector {
        grid-template-columns: 1fr 1fr;
      }

      .sector .grow {
        grid-column: 1 / -1;
      }
    }

    .remove {
      align-self: center;
    }

    .small {
      font-size: 0.85rem;
    }

    .total.over strong {
      color: var(--color-danger);
    }
  `,
})
export class VenueForm {
  readonly busy = input(false);
  readonly cancellable = input(true);
  readonly submitted = output<NewVenue>();
  readonly cancelled = output<void>();

  protected readonly maxSeats = MAX_SEATS_PER_VENUE;
  protected readonly maxSectors = MAX_SECTORS;
  protected readonly form = new FormGroup(
    {
      name: new FormControl('', {
        nonNullable: true,
        validators: [Validators.required, Validators.maxLength(120)],
      }),
      city: new FormControl('', {
        nonNullable: true,
        validators: [Validators.required, Validators.maxLength(80)],
      }),
      address: new FormControl('', {
        nonNullable: true,
        validators: [Validators.required, Validators.maxLength(200)],
      }),
      sectors: new FormArray<SectorForm>([sectorForm('Pista', 10, 20)]),
    },
    { validators: withinSeatLimit },
  );
  protected readonly totalSeats = toSignal(
    this.form.valueChanges.pipe(
      startWith(null),
      map(() => seatCount(this.form)),
    ),
    { initialValue: 0 },
  );

  protected addSector(): void {
    this.form.controls.sectors.push(sectorForm('', 5, 10));
  }

  protected removeSector(index: number): void {
    this.form.controls.sectors.removeAt(index);
  }

  protected submit(): void {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) {
      return;
    }
    const { name, city, address, sectors } = this.form.getRawValue();
    this.submitted.emit({
      name: name.trim(),
      city: city.trim(),
      address: address.trim(),
      sectors: sectors.map((sector) => ({ ...sector, name: sector.name.trim() })),
    });
  }
}

function sectorForm(name: string, rows: number, seats: number): SectorForm {
  const count = [Validators.required, Validators.min(1), Validators.max(100)];
  return new FormGroup({
    name: new FormControl(name, {
      nonNullable: true,
      validators: [Validators.required, Validators.maxLength(60)],
    }),
    rowCount: new FormControl(rows, { nonNullable: true, validators: count }),
    seatsPerRow: new FormControl(seats, { nonNullable: true, validators: count }),
  });
}

function seatCount(form: AbstractControl): number {
  const sectors = form.get('sectors') as FormArray<SectorForm> | null;
  return (sectors?.controls ?? []).reduce((total, sector) => {
    const { rowCount, seatsPerRow } = sector.getRawValue();
    return total + (Number(rowCount) || 0) * (Number(seatsPerRow) || 0);
  }, 0);
}

function withinSeatLimit(form: AbstractControl): ValidationErrors | null {
  return seatCount(form) > MAX_SEATS_PER_VENUE ? { seatLimit: true } : null;
}
