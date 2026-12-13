import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterLink } from '@angular/router';

@Component({
  selector: 'app-access-denied-page',
  imports: [RouterLink],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <h1>Sem acesso</h1>
        <p class="muted">
          Sua conta não tem permissão para abrir essa página. Se você organiza eventos, entre com a
          conta de organizador.
        </p>
      </header>
      <div class="actions">
        <a class="button button--primary" routerLink="/">Voltar para a vitrine</a>
      </div>
    </section>
  `,
})
export class AccessDeniedPage {}
