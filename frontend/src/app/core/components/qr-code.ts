import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { encode } from 'uqr';

/** A QR code drawn as one SVG path, dark on white with a quiet border: the Pix copia e cola or a signed ticket. */
@Component({
  selector: 'app-qr-code',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <svg
      [attr.viewBox]="viewBox()"
      [attr.width]="size()"
      [attr.height]="size()"
      role="img"
      [attr.aria-label]="label()"
      shape-rendering="crispEdges"
    >
      <rect [attr.width]="modules()" [attr.height]="modules()" fill="#fff" />
      <path [attr.d]="path()" fill="#000" />
    </svg>
  `,
  styles: `
    :host {
      display: inline-block;
      line-height: 0;
    }

    svg {
      border-radius: 0.5rem;
    }
  `,
})
export class QrCode {
  readonly value = input.required<string>();
  readonly label = input.required<string>();
  readonly size = input(200);

  private readonly code = computed(() => encode(this.value(), { ecc: 'M', border: 3 }));
  protected readonly modules = computed(() => this.code().size);
  protected readonly viewBox = computed(() => `0 0 ${this.modules()} ${this.modules()}`);

  /** One rectangle per run of dark modules in a row keeps the path short. */
  protected readonly path = computed(() => {
    const parts: string[] = [];
    this.code().data.forEach((row, y) => {
      let x = 0;
      while (x < row.length) {
        if (!row[x]) {
          x++;
          continue;
        }
        const start = x;
        while (x < row.length && row[x]) {
          x++;
        }
        parts.push(`M${start} ${y}h${x - start}v1h${start - x}z`);
      }
    });
    return parts.join('');
  });
}
