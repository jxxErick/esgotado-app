import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  input,
  output,
  signal,
} from '@angular/core';

/** Minutes and seconds left until {@code until}, said once when time is up (the hold and the Pix deadline). */
@Component({
  selector: 'app-countdown',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<time role="timer" [attr.datetime]="until()" [class.urgent]="urgent()">{{
    text()
  }}</time>`,
  styles: `
    time {
      font-variant-numeric: tabular-nums;
      font-weight: 700;
    }

    .urgent {
      color: var(--color-warning);
    }
  `,
})
export class Countdown {
  readonly until = input.required<string>();
  readonly expired = output<void>();

  private readonly now = signal(Date.now());
  private announcedFor: string | null = null;

  protected readonly remaining = computed(() => Math.max(0, Date.parse(this.until()) - this.now()));
  protected readonly urgent = computed(() => this.remaining() < 60_000);
  protected readonly text = computed(() => {
    const seconds = Math.ceil(this.remaining() / 1000);
    const hours = Math.floor(seconds / 3600);
    const clock = `${pad(Math.floor((seconds % 3600) / 60))}:${pad(seconds % 60)}`;
    return hours > 0 ? `${hours}:${clock}` : clock;
  });

  constructor() {
    const timer = setInterval(() => this.now.set(Date.now()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(timer));
    effect(() => {
      const until = this.until();
      if (this.remaining() === 0 && this.announcedFor !== until) {
        this.announcedFor = until;
        this.expired.emit();
      }
    });
  }
}

function pad(value: number): string {
  return String(value).padStart(2, '0');
}
