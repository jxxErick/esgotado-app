import {
  ChangeDetectionStrategy,
  Component,
  computed,
  effect,
  inject,
  signal,
} from '@angular/core';
import { FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { FieldErrorPipe } from '../../../core/pipes/field-error.pipe';
import {
  CALM,
  ChaosMode,
  ChaosSettings,
  MAX_LATENCY_MS,
  MAX_WEBHOOK_DELAY_SECONDS,
} from '../models/chaos';
import { ChaosApi } from '../services/chaos-api';

type ChaosForm = FormGroup<{
  latencyMs: FormControl<number>;
  errorPercent: FormControl<number>;
  webhookDelaySeconds: FormControl<number>;
  duplicateWebhooks: FormControl<boolean>;
  cardDeclinePercent: FormControl<number>;
}>;

/**
 * The bank's chaos mode (RF28): the admin makes the simulated bank slow, unstable and full of surprises, and the
 * sales have to go on. Every change applies to the next calls at once; turning it off brings back a calm bank.
 */
@Component({
  selector: 'app-chaos-page',
  imports: [ReactiveFormsModule, FieldErrorPipe, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <h1>Modo caos do banco</h1>
        <p class="muted">
          O banco simulado fica lento, falha de propósito e manda webhooks repetidos ou atrasados.
          As vendas precisam continuar: o pagamento tenta de novo, abre o circuit breaker quando o
          banco cai e devolve o dinheiro que chega depois do prazo.
        </p>
      </header>

      @if (mode.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else if (mode.hasValue()) {
        <p class="status" role="status">
          @if (mode.value().active) {
            <span class="badge badge--danger">Caos ligado</span>
            <span>{{ summary() }}</span>
          } @else {
            <span class="badge badge--success">Banco calmo</span>
            <span>Nada atrapalha o banco agora.</span>
          }
        </p>

        @if (saved(); as saved) {
          <p class="alert alert--success">{{ saved }}</p>
        }
        <app-problem-alert [problem]="problem()" />

        <form class="card" [formGroup]="form" (ngSubmit)="submit()" novalidate>
          <fieldset class="group">
            <legend>Chamadas do pagamento ao banco</legend>
            <div class="columns">
              <div class="field">
                <label for="chaos-latency">Latência (ms)</label>
                @let latencyError = form.controls.latencyMs | fieldError;
                <input
                  id="chaos-latency"
                  type="number"
                  inputmode="numeric"
                  min="0"
                  [max]="maxLatency"
                  step="100"
                  formControlName="latencyMs"
                  [attr.aria-invalid]="latencyError ? true : null"
                  aria-describedby="chaos-latency-hint chaos-latency-error"
                />
                <small id="chaos-latency-hint">
                  Espera antes de cada resposta. Acima de 3.000 ms o pagamento desiste da chamada e
                  tenta de novo, com a mesma chave de idempotência.
                </small>
                <p class="error" id="chaos-latency-error">{{ latencyError }}</p>
              </div>
              <div class="field">
                <label for="chaos-errors">Falhas (%)</label>
                @let errorsError = form.controls.errorPercent | fieldError;
                <input
                  id="chaos-errors"
                  type="number"
                  inputmode="decimal"
                  min="0"
                  max="100"
                  formControlName="errorPercent"
                  [attr.aria-invalid]="errorsError ? true : null"
                  aria-describedby="chaos-errors-hint chaos-errors-error"
                />
                <small id="chaos-errors-hint">
                  Parte das chamadas que o banco responde com 503. Com metade falhando, o circuit
                  breaker abre e um job refaz as cobranças depois.
                </small>
                <p class="error" id="chaos-errors-error">{{ errorsError }}</p>
              </div>
            </div>
          </fieldset>

          <fieldset class="group">
            <legend>Webhooks</legend>
            <div class="columns">
              <div class="field">
                <label for="chaos-delay">Atraso (s)</label>
                @let delayError = form.controls.webhookDelaySeconds | fieldError;
                <input
                  id="chaos-delay"
                  type="number"
                  inputmode="numeric"
                  min="0"
                  [max]="maxDelay"
                  formControlName="webhookDelaySeconds"
                  [attr.aria-invalid]="delayError ? true : null"
                  aria-describedby="chaos-delay-hint chaos-delay-error"
                />
                <small id="chaos-delay-hint">
                  Espera antes de o banco avisar a loja. Se passar do prazo do pedido, o pagamento
                  que chegou tarde vira estorno.
                </small>
                <p class="error" id="chaos-delay-error">{{ delayError }}</p>
              </div>
              <div class="field">
                <span class="label">Repetição</span>
                <label class="choice">
                  <input type="checkbox" formControlName="duplicateWebhooks" />
                  Mandar cada webhook duas vezes
                </label>
                <small>A loja reconhece a repetição pelo id do evento e aplica uma vez só.</small>
              </div>
            </div>
          </fieldset>

          <fieldset class="group">
            <legend>Cartão</legend>
            <div class="columns">
              <div class="field">
                <label for="chaos-declines">Recusas (%)</label>
                @let declinesError = form.controls.cardDeclinePercent | fieldError;
                <input
                  id="chaos-declines"
                  type="number"
                  inputmode="decimal"
                  min="0"
                  max="100"
                  formControlName="cardDeclinePercent"
                  [attr.aria-invalid]="declinesError ? true : null"
                  aria-describedby="chaos-declines-hint chaos-declines-error"
                />
                <small id="chaos-declines-hint">
                  Parte dos cartões que o banco recusa. O pedido é cancelado e os assentos voltam
                  para a venda.
                </small>
                <p class="error" id="chaos-declines-error">{{ declinesError }}</p>
              </div>
            </div>
          </fieldset>

          <div class="actions">
            <button type="submit" class="button button--primary" [disabled]="saving()">
              {{ saving() ? 'Aplicando…' : 'Aplicar' }}
            </button>
            <button
              type="button"
              class="button button--ghost"
              [disabled]="saving()"
              (click)="turnOff()"
            >
              Desligar o caos
            </button>
          </div>
        </form>
      } @else {
        <p class="loading">Carregando o modo caos…</p>
      }
    </section>
  `,
  styles: `
    .page-header p {
      max-width: 46rem;
    }

    .status {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 0.4rem 0.75rem;
      font-weight: 600;
    }

    form {
      max-width: 52rem;
      gap: 1.25rem;
    }

    .group {
      display: grid;
      gap: 0.5rem;
      padding-top: 0.9rem;
      border-top: 1.5px solid var(--color-border);
    }

    .group:first-of-type {
      padding-top: 0;
      border-top: 0;
    }

    legend {
      padding: 0;
      font-family: var(--display);
      font-size: 1.05rem;
      font-weight: 800;
      font-stretch: 80%;
      letter-spacing: 0.04em;
      text-transform: uppercase;
    }

    .columns {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 16rem), 1fr));
      gap: 0.5rem 1.25rem;
      align-items: start;
    }

    .label {
      font-weight: 700;
    }
  `,
})
export class ChaosPage {
  private readonly api = inject(ChaosApi);

  protected readonly maxLatency = MAX_LATENCY_MS;
  protected readonly maxDelay = MAX_WEBHOOK_DELAY_SECONDS;
  protected readonly mode = this.api.mode();
  protected readonly saving = signal(false);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly saved = signal<string | null>(null);
  protected readonly form: ChaosForm = new FormGroup({
    latencyMs: new FormControl(0, { nonNullable: true, validators: count(MAX_LATENCY_MS) }),
    errorPercent: new FormControl(0, { nonNullable: true, validators: count(100) }),
    webhookDelaySeconds: new FormControl(0, {
      nonNullable: true,
      validators: count(MAX_WEBHOOK_DELAY_SECONDS),
    }),
    duplicateWebhooks: new FormControl(false, { nonNullable: true }),
    cardDeclinePercent: new FormControl(0, { nonNullable: true, validators: count(100) }),
  });

  /** "800 ms de latência · 30% das chamadas falham · …", only what is on. */
  protected readonly summary = computed(() =>
    this.mode.hasValue() ? describe(this.mode.value()) : '',
  );

  constructor() {
    // What the bank has now fills the form, unless the admin is in the middle of changing it
    effect(() => {
      if (this.mode.hasValue() && this.form.pristine) {
        this.form.setValue(toForm(this.mode.value()));
      }
    });
  }

  protected submit(): void {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.saving()) {
      return;
    }
    void this.apply(fromForm(this.form.getRawValue()));
  }

  protected turnOff(): void {
    this.form.setValue(toForm(CALM));
    void this.apply(CALM);
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }

  private async apply(settings: ChaosSettings): Promise<void> {
    this.saving.set(true);
    this.problem.set(null);
    this.saved.set(null);
    try {
      const mode = await firstValueFrom(this.api.change(settings));
      this.form.markAsPristine();
      this.mode.set(mode);
      this.saved.set(
        mode.active
          ? 'Caos aplicado: as próximas chamadas ao banco já sentem.'
          : 'Caos desligado: o banco voltou ao normal.',
      );
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.saving.set(false);
    }
  }
}

function count(max: number) {
  return [Validators.required, Validators.min(0), Validators.max(max)];
}

function toForm(settings: ChaosSettings) {
  return {
    latencyMs: settings.latencyMs,
    errorPercent: percentOf(settings.errorRate),
    webhookDelaySeconds: settings.webhookDelaySeconds,
    duplicateWebhooks: settings.duplicateWebhooks,
    cardDeclinePercent: percentOf(settings.cardDeclineRate),
  };
}

function fromForm(value: ReturnType<ChaosForm['getRawValue']>): ChaosSettings {
  return {
    latencyMs: Math.round(value.latencyMs),
    errorRate: shareOf(value.errorPercent),
    duplicateWebhooks: value.duplicateWebhooks,
    webhookDelaySeconds: Math.round(value.webhookDelaySeconds),
    cardDeclineRate: shareOf(value.cardDeclinePercent),
  };
}

/** 0.3 shows as 30, without the float noise of 0.07 * 100. */
function percentOf(share: number): number {
  return Math.round(share * 1000) / 10;
}

function shareOf(percent: number): number {
  return Math.round(percent * 100) / 10_000;
}

function describe(mode: ChaosMode): string {
  const parts: string[] = [];
  if (mode.latencyMs > 0) {
    parts.push(`${mode.latencyMs.toLocaleString('pt-BR')} ms de latência`);
  }
  if (mode.errorRate > 0) {
    parts.push(`${formatPercent(mode.errorRate)} das chamadas falham`);
  }
  if (mode.webhookDelaySeconds > 0) {
    parts.push(`webhooks ${mode.webhookDelaySeconds.toLocaleString('pt-BR')} s atrasados`);
  }
  if (mode.duplicateWebhooks) {
    parts.push('webhooks em dobro');
  }
  if (mode.cardDeclineRate > 0) {
    parts.push(`${formatPercent(mode.cardDeclineRate)} dos cartões recusados`);
  }
  return parts.join(' · ');
}

function formatPercent(share: number): string {
  return `${percentOf(share).toLocaleString('pt-BR')}%`;
}
