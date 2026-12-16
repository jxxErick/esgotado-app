import { DOCUMENT, DatePipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  computed,
  inject,
  signal,
  viewChild,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import { CheckInAnswer } from '../components/check-in-answer';
import { CameraProblem } from '../models/camera-problem';
import { CheckIn, GATE_NAME_MAX_LENGTH, GateEvent, GateSetup } from '../models/check-in';
import { GateApi } from '../services/gate-api';
import { GateSetupMemory } from '../services/gate-setup-memory';
import { QrCamera } from '../services/qr-camera';

/** The same QR seen again within this pause is the same person still in front of the camera, not a new read. */
const SAME_QR_PAUSE_MS = 3000;

interface Read {
  readonly checkIn: CheckIn;
  readonly at: Date;
}

interface Work {
  readonly event: GateEvent;
  readonly gate: string;
}

/**
 * The gate (RF22, RF23): pick the show and name the gate once, then every QR the camera sees, or a USB reader types,
 * gets a big answer. The phone remembers the show and the gate for the next time.
 */
@Component({
  selector: 'app-gate-page',
  imports: [DatePipe, ReactiveFormsModule, FieldErrorPipe, ProblemAlert, CheckInAnswer],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page gate">
      <header class="page-header">
        <p class="eyebrow">Portaria</p>
        @if (working(); as work) {
          <h1>{{ work.event.title }}</h1>
          <p class="muted when">
            {{ work.event.startsAt | date: "EEEE, d 'de' MMMM 'às' HH:mm" }} ·
            {{ work.event.venueName }}
          </p>
        } @else {
          <h1>Conferir ingressos</h1>
          <p class="muted">
            Escolha o evento e dê um nome a este portão. O aparelho lembra os dois.
          </p>
        }
      </header>

      @if (events.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)">
          <div class="actions">
            <button type="button" class="button button--small" (click)="events.reload()">
              Tentar de novo
            </button>
          </div>
        </app-problem-alert>
      } @else if (!events.hasValue()) {
        <p class="loading">Carregando os eventos…</p>
      } @else if (working(); as work) {
        <div class="gate-bar">
          <p>
            Portão: <strong>{{ work.gate }}</strong>
          </p>
          <button type="button" class="button button--ghost button--small" (click)="change()">
            Trocar evento ou portão
          </button>
        </div>

        <div class="answer-slot" role="status">
          @if (lastRead(); as read) {
            <app-check-in-answer [answer]="read.checkIn" [readAt]="read.at" />
          } @else if (!readProblem()) {
            <p class="waiting">Aponte a câmera para o QR do ingresso.</p>
          }
        </div>
        <app-problem-alert [problem]="readProblem()" />

        <div class="viewfinder" [class.viewfinder--on]="camera() === 'on'">
          <video #viewfinder muted playsinline aria-label="Imagem da câmera"></video>
          @if (camera() !== 'on') {
            <div class="viewfinder-off">
              <button
                type="button"
                class="button button--primary"
                [disabled]="camera() === 'starting'"
                (click)="turnCameraOn()"
              >
                {{ camera() === 'starting' ? 'Abrindo a câmera…' : 'Ligar a câmera' }}
              </button>
            </div>
          }
        </div>
        @if (cameraProblem(); as problem) {
          <div class="alert alert--warning" role="alert">
            <p>{{ problem.message }}</p>
          </div>
        }
        @if (camera() === 'on') {
          <div class="actions">
            <button
              type="button"
              class="button button--ghost button--small"
              (click)="turnCameraOff()"
            >
              Desligar a câmera
            </button>
          </div>
        }

        <form class="card manual" [formGroup]="manual" (ngSubmit)="typed()">
          <label for="gate-code">Código do ingresso</label>
          <p class="muted small" id="gate-code-hint">
            Para um leitor USB ou quando a câmera não lê: o leitor digita o código e aperta Enter.
          </p>
          <div class="manual-row">
            <input
              id="gate-code"
              formControlName="code"
              autocomplete="off"
              autocapitalize="off"
              spellcheck="false"
              enterkeyhint="go"
              aria-describedby="gate-code-hint"
            />
            <button type="submit" class="button" [disabled]="busy()">Conferir</button>
          </div>
        </form>
      } @else {
        @if (lostEvent()) {
          <div class="alert alert--info">
            <p>O evento que este aparelho conferia não está mais na lista. Escolha outro.</p>
          </div>
        }
        @if (eventList().length === 0) {
          <p class="empty">Nenhum evento para conferir agora.</p>
        } @else {
          <form class="card setup" [formGroup]="setupForm" (ngSubmit)="start()" novalidate>
            <div class="field">
              <label for="gate-event">Evento</label>
              @let eventError = setupForm.controls.eventId | fieldError;
              <select
                id="gate-event"
                formControlName="eventId"
                [attr.aria-invalid]="eventError ? true : null"
                aria-describedby="gate-event-error"
              >
                <option value="" disabled>Escolha o evento</option>
                @for (event of eventList(); track event.eventId) {
                  <option [value]="event.eventId">
                    {{ event.title }} · {{ event.startsAt | date: "dd/MM 'às' HH:mm" }} ·
                    {{ event.venueName }}
                  </option>
                }
              </select>
              <p class="error" id="gate-event-error">{{ eventError }}</p>
            </div>
            <div class="field">
              <label for="gate-name">Nome do portão</label>
              @let gateError = setupForm.controls.gate | fieldError;
              <input
                id="gate-name"
                formControlName="gate"
                [attr.maxlength]="gateNameMax"
                [attr.aria-invalid]="gateError ? true : null"
                aria-describedby="gate-name-hint gate-name-error"
              />
              <small id="gate-name-hint">
                Aparece para quem ler o mesmo ingresso depois, em outro portão.
              </small>
              <p class="error" id="gate-name-error">{{ gateError }}</p>
            </div>
            <div class="actions">
              <button type="submit" class="button button--primary">Começar a conferir</button>
              @if (editing() && setup()) {
                <button type="button" class="button button--ghost" (click)="editing.set(false)">
                  Cancelar
                </button>
              }
            </div>
          </form>
        }
      }
    </section>
  `,
  styles: `
    .gate {
      max-width: 40rem;
    }

    .gate-bar {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 0.5rem 1rem;
    }

    .answer-slot {
      min-height: 9rem;
    }

    .waiting {
      display: grid;
      place-items: center;
      min-height: 9rem;
      padding: 1rem;
      border: 2px dashed var(--color-border);
      border-radius: var(--radius);
      color: var(--color-muted);
      text-align: center;
    }

    .viewfinder {
      position: relative;
      width: min(100%, 66vh);
      aspect-ratio: 4 / 3;
      margin-inline: auto;
      overflow: hidden;
      border-radius: var(--radius);
      background: #000;
    }

    .viewfinder video {
      display: block;
      width: 100%;
      height: 100%;
      object-fit: cover;
    }

    .viewfinder--on::after {
      content: '';
      position: absolute;
      inset: 16.7% 25%;
      border: 3px solid rgb(255 255 255 / 0.85);
      border-radius: var(--radius);
      pointer-events: none;
    }

    .viewfinder-off {
      position: absolute;
      inset: 0;
      display: grid;
      place-items: center;
      padding: 1rem;
    }

    .manual {
      gap: 0.5rem;
    }

    .manual label {
      font-weight: 700;
    }

    .manual-row {
      display: flex;
      gap: 0.5rem;
    }

    .manual-row input {
      flex: 1;
      min-width: 0;
    }

    .small {
      font-size: 0.85rem;
    }
  `,
})
export class GatePage {
  private readonly api = inject(GateApi);
  private readonly memory = inject(GateSetupMemory);
  private readonly qrCamera = inject(QrCamera);
  private readonly document = inject(DOCUMENT);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly events = this.api.events();
  protected readonly eventList = computed(() =>
    this.events.hasValue() ? this.events.value() : [],
  );
  protected readonly setup = signal<GateSetup | null>(this.memory.recall());
  protected readonly editing = signal(false);

  /** The show and gate being checked, once both are known and the show is still on the list. */
  protected readonly working = computed<Work | null>(() => {
    const setup = this.setup();
    if (!setup || this.editing()) {
      return null;
    }
    const event = this.eventList().find((candidate) => candidate.eventId === setup.eventId);
    return event ? { event, gate: setup.gate } : null;
  });

  /** The phone remembers a show that is no longer on the list: it has ended. */
  protected readonly lostEvent = computed(
    () => !!this.setup() && !this.editing() && this.events.hasValue() && !this.working(),
  );

  protected readonly camera = signal<'off' | 'starting' | 'on'>('off');
  protected readonly cameraProblem = signal<CameraProblem | null>(null);
  protected readonly busy = signal(false);
  protected readonly lastRead = signal<Read | null>(null);
  protected readonly readProblem = signal<ApiProblem | null>(null);

  protected readonly gateNameMax = GATE_NAME_MAX_LENGTH;
  protected readonly setupForm = new FormGroup({
    eventId: new FormControl('', { nonNullable: true, validators: [Validators.required] }),
    gate: new FormControl(this.setup()?.gate ?? 'Portão 1', {
      nonNullable: true,
      validators: [Validators.required, Validators.maxLength(GATE_NAME_MAX_LENGTH)],
    }),
  });
  protected readonly manual = new FormGroup({
    code: new FormControl('', { nonNullable: true }),
  });

  private readonly viewfinder = viewChild<ElementRef<HTMLVideoElement>>('viewfinder');
  private lastQr: string | null = null;
  private lastSeenAt = 0;
  private destroyed = false;

  constructor() {
    this.destroyRef.onDestroy(() => {
      this.destroyed = true;
      this.qrCamera.stop();
    });
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }

  protected start(): void {
    const gate = this.setupForm.controls.gate;
    if (!gate.value.trim()) {
      gate.setErrors({ required: true });
    }
    this.setupForm.markAllAsTouched();
    if (this.setupForm.invalid) {
      return;
    }
    const setup: GateSetup = {
      eventId: this.setupForm.controls.eventId.value,
      gate: gate.value.trim(),
    };
    this.memory.remember(setup);
    this.setup.set(setup);
    this.editing.set(false);
    this.lastRead.set(null);
    this.readProblem.set(null);
    this.lastQr = null;
  }

  protected change(): void {
    this.turnCameraOff();
    const setup = this.setup();
    if (setup) {
      this.setupForm.setValue({ eventId: setup.eventId, gate: setup.gate });
    }
    this.editing.set(true);
  }

  protected async turnCameraOn(): Promise<void> {
    const video = this.viewfinder()?.nativeElement;
    if (!video || this.camera() !== 'off') {
      return;
    }
    this.cameraProblem.set(null);
    this.camera.set('starting');
    try {
      await this.qrCamera.start(video, (text) => this.seen(text));
      if (this.destroyed) {
        this.qrCamera.stop();
        return;
      }
      this.camera.set('on');
    } catch (error) {
      this.camera.set('off');
      this.cameraProblem.set(error instanceof CameraProblem ? error : CameraProblem.from(error));
    }
  }

  protected turnCameraOff(): void {
    this.qrCamera.stop();
    this.camera.set('off');
  }

  /** A USB reader types the code and presses Enter, like a person would. */
  protected typed(): void {
    const text = this.manual.controls.code.value.trim();
    if (!text || this.busy()) {
      return;
    }
    this.manual.reset();
    this.check(text);
  }

  /** Every QR the camera sees; one held in front of it is read once. */
  private seen(text: string): void {
    if (this.busy()) {
      return;
    }
    const now = Date.now();
    if (text === this.lastQr && now - this.lastSeenAt < SAME_QR_PAUSE_MS) {
      this.lastSeenAt = now;
      return;
    }
    this.lastQr = text;
    this.lastSeenAt = now;
    this.check(text);
  }

  private check(text: string): void {
    const work = this.working();
    if (!work) {
      return;
    }
    this.busy.set(true);
    this.api
      .checkIn(work.event.eventId, work.gate, text)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (checkIn) => {
          this.busy.set(false);
          this.readProblem.set(null);
          this.lastRead.set({ checkIn, at: new Date() });
          this.vibrate(checkIn.result === 'VALID');
        },
        error: (error: unknown) => {
          this.busy.set(false);
          // Nothing was decided, so the same QR may be read again right away
          this.lastQr = null;
          this.lastRead.set(null);
          this.readProblem.set(ApiProblem.from(error));
        },
      });
  }

  private vibrate(letIn: boolean): void {
    try {
      this.document.defaultView?.navigator.vibrate?.(letIn ? 120 : [220, 90, 220]);
    } catch {
      // no vibration on this device
    }
  }
}
