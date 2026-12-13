import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import {
  AbstractControl,
  FormControl,
  FormGroup,
  ReactiveFormsModule,
  ValidationErrors,
  Validators,
} from '@angular/forms';
import { map, startWith } from 'rxjs';
import { EVENT_CATEGORIES, EventCategory } from '../../../core/models/event-category';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import { NewEvent, Venue } from '../models/organizer';

/** A new event draft: where, when, how many seats per order and whether a queue holds the rush (RF27, RF01). */
@Component({
  selector: 'app-event-form',
  imports: [ReactiveFormsModule, FieldErrorPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <form class="card" [formGroup]="form" (ngSubmit)="submit()" novalidate>
      @let venueError = form.controls.venueId | fieldError;
      <div class="field">
        <label for="event-venue">Local</label>
        <select
          id="event-venue"
          formControlName="venueId"
          [attr.aria-invalid]="venueError ? true : null"
          aria-describedby="event-venue-error"
        >
          <option value="" disabled>Escolha um local</option>
          @for (venue of venues(); track venue.id) {
            <option [value]="venue.id">
              {{ venue.name }} · {{ venue.city }} ({{ venue.seatCount }} lugares)
            </option>
          }
        </select>
        <p class="error" id="event-venue-error">{{ venueError }}</p>
      </div>

      @let titleError = form.controls.title | fieldError;
      <div class="field">
        <label for="event-title">Nome do evento</label>
        <input
          id="event-title"
          formControlName="title"
          maxlength="120"
          [attr.aria-invalid]="titleError ? true : null"
          aria-describedby="event-title-error"
        />
        <p class="error" id="event-title-error">{{ titleError }}</p>
      </div>

      @let descriptionError = form.controls.description | fieldError;
      <div class="field">
        <label for="event-description">Descrição <span class="muted">(opcional)</span></label>
        <textarea
          id="event-description"
          rows="4"
          formControlName="description"
          maxlength="2000"
          [attr.aria-invalid]="descriptionError ? true : null"
          aria-describedby="event-description-error"
        ></textarea>
        <p class="error" id="event-description-error">{{ descriptionError }}</p>
      </div>

      <div class="columns">
        <div class="field">
          <label for="event-category">Categoria</label>
          <select id="event-category" formControlName="category">
            @for (option of categories; track option.value) {
              <option [value]="option.value">{{ option.label }}</option>
            }
          </select>
        </div>
        @let startsAtError = form.controls.startsAt | fieldError;
        <div class="field">
          <label for="event-starts-at">Data e hora</label>
          <input
            id="event-starts-at"
            type="datetime-local"
            formControlName="startsAt"
            [attr.aria-invalid]="startsAtError ? true : null"
            aria-describedby="event-starts-at-error"
          />
          <p class="error" id="event-starts-at-error">{{ startsAtError }}</p>
        </div>
        @let maxSeatsError = form.controls.maxSeatsPerOrder | fieldError;
        <div class="field">
          <label for="event-max-seats">Assentos por pedido</label>
          <input
            id="event-max-seats"
            type="number"
            inputmode="numeric"
            min="1"
            max="10"
            formControlName="maxSeatsPerOrder"
            [attr.aria-invalid]="maxSeatsError ? true : null"
            aria-describedby="event-max-seats-error"
          />
          <p class="error" id="event-max-seats-error">{{ maxSeatsError }}</p>
        </div>
      </div>

      <fieldset class="waiting-room" formGroupName="waitingRoom">
        <legend>Fila virtual</legend>
        <label class="check">
          <input type="checkbox" formControlName="enabled" />
          Abrir as vendas com fila virtual
        </label>
        @if (waitingRoomOn()) {
          @let batchError = form.controls.waitingRoom.controls.batchSize | fieldError;
          @let intervalError = form.controls.waitingRoom.controls.intervalSeconds | fieldError;
          <div class="columns">
            <div class="field">
              <label for="event-batch">Pessoas liberadas por vez</label>
              <input
                id="event-batch"
                type="number"
                inputmode="numeric"
                min="1"
                max="1000"
                formControlName="batchSize"
                [attr.aria-invalid]="batchError ? true : null"
                aria-describedby="event-batch-error"
              />
              <p class="error" id="event-batch-error">{{ batchError }}</p>
            </div>
            <div class="field">
              <label for="event-interval">A cada (segundos)</label>
              <input
                id="event-interval"
                type="number"
                inputmode="numeric"
                min="1"
                max="300"
                formControlName="intervalSeconds"
                [attr.aria-invalid]="intervalError ? true : null"
                aria-describedby="event-interval-error"
              />
              <p class="error" id="event-interval-error">{{ intervalError }}</p>
            </div>
          </div>
        } @else {
          <p class="muted small">Sem fila, quem chega primeiro escolhe primeiro.</p>
        }
      </fieldset>

      <div class="actions">
        <button type="submit" class="button button--primary" [disabled]="busy()">
          {{ busy() ? 'Criando…' : 'Criar rascunho' }}
        </button>
      </div>
    </form>
  `,
  styles: `
    .columns {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 12rem), 1fr));
      gap: 0 1rem;
    }

    .waiting-room {
      display: grid;
      gap: 0.5rem;
      margin: 0;
      padding: 0.75rem;
      border: 1px solid var(--color-border);
      border-radius: var(--radius-small);
    }

    legend {
      padding: 0 0.25rem;
      font-weight: 700;
    }

    .check {
      display: flex;
      align-items: center;
      gap: 0.5rem;
    }

    .small {
      font-size: 0.85rem;
    }
  `,
})
export class EventForm {
  readonly venues = input.required<readonly Venue[]>();
  readonly busy = input(false);
  readonly submitted = output<NewEvent>();

  protected readonly categories = EVENT_CATEGORIES;
  protected readonly form = new FormGroup({
    venueId: new FormControl('', { nonNullable: true, validators: [Validators.required] }),
    title: new FormControl('', {
      nonNullable: true,
      validators: [Validators.required, Validators.maxLength(120)],
    }),
    description: new FormControl('', {
      nonNullable: true,
      validators: [Validators.maxLength(2000)],
    }),
    category: new FormControl<EventCategory>('SHOW', { nonNullable: true }),
    startsAt: new FormControl('', {
      nonNullable: true,
      validators: [Validators.required, inTheFuture],
    }),
    maxSeatsPerOrder: new FormControl(4, {
      nonNullable: true,
      validators: [Validators.required, Validators.min(1), Validators.max(10)],
    }),
    waitingRoom: new FormGroup({
      enabled: new FormControl(false, { nonNullable: true }),
      batchSize: new FormControl(50, {
        nonNullable: true,
        validators: [Validators.required, Validators.min(1), Validators.max(1000)],
      }),
      intervalSeconds: new FormControl(10, {
        nonNullable: true,
        validators: [Validators.required, Validators.min(1), Validators.max(300)],
      }),
    }),
  });
  protected readonly waitingRoomOn = toSignal(
    this.form.controls.waitingRoom.controls.enabled.valueChanges.pipe(
      startWith(this.form.controls.waitingRoom.controls.enabled.value),
      map(Boolean),
    ),
    { initialValue: false },
  );

  protected submit(): void {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) {
      return;
    }
    const { venueId, title, description, category, startsAt, maxSeatsPerOrder, waitingRoom } =
      this.form.getRawValue();
    this.submitted.emit({
      venueId,
      title: title.trim(),
      description: description.trim() || null,
      category,
      // The field holds local time; the API takes an instant
      startsAt: new Date(startsAt).toISOString(),
      maxSeatsPerOrder: Number(maxSeatsPerOrder),
      waitingRoom: {
        enabled: waitingRoom.enabled,
        batchSize: Number(waitingRoom.batchSize),
        intervalSeconds: Number(waitingRoom.intervalSeconds),
      },
    });
  }
}

function inTheFuture(control: AbstractControl<string>): ValidationErrors | null {
  const when = Date.parse(control.value);
  return control.value && !(when > Date.now()) ? { future: true } : null;
}
