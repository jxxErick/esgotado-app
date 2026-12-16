import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive } from '@angular/router';
import { AuthService } from '../auth/auth.service';

@Component({
  selector: 'app-top-bar',
  imports: [RouterLink, RouterLinkActive],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <header>
      <a class="brand" routerLink="/">
        <img src="favicon.svg" alt="" width="32" height="32" />
        Esgotado
      </a>
      <nav aria-label="Principal">
        <a routerLink="/" routerLinkActive="active" [routerLinkActiveOptions]="{ exact: true }">
          Vitrine
        </a>
        @if (auth.loggedIn()) {
          <a routerLink="/ingressos" routerLinkActive="active">Meus ingressos</a>
          <a routerLink="/pedidos" routerLinkActive="active">Meus pedidos</a>
        }
        @if (auth.hasRole('organizer')) {
          <a routerLink="/organizador" routerLinkActive="active">Organizador</a>
        }
        @if (auth.hasRole('gate')) {
          <a routerLink="/portaria" routerLinkActive="active">Portaria</a>
        }
      </nav>
      <div class="session">
        @if (auth.user(); as user) {
          <span class="greeting">Olá, {{ user.name }}</span>
          <button type="button" class="button button--ghost button--small" (click)="logout()">
            Sair
          </button>
        } @else {
          <button type="button" class="button button--primary button--small" (click)="login()">
            Entrar
          </button>
        }
      </div>
    </header>
  `,
  styles: `
    header {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 0.5rem 1.25rem;
      padding: 0.75rem 1rem;
      border-bottom: 1px solid var(--color-border);
      background: var(--color-surface);
    }

    .brand {
      display: inline-flex;
      align-items: center;
      gap: 0.5rem;
      color: var(--color-text);
      font-size: 1.25rem;
      font-weight: 800;
      letter-spacing: 0.02em;
      text-decoration: none;
    }

    nav {
      display: flex;
      flex-wrap: wrap;
      gap: 0.25rem 1rem;
    }

    nav a {
      padding: 0.35rem 0;
      color: var(--color-muted);
      font-weight: 600;
      text-decoration: none;
    }

    nav a.active,
    nav a:hover {
      color: var(--color-text);
      box-shadow: inset 0 -2px 0 var(--color-accent);
    }

    .session {
      display: flex;
      align-items: center;
      gap: 0.75rem;
      margin-left: auto;
    }

    .greeting {
      color: var(--color-muted);
    }
  `,
})
export class TopBar {
  protected readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  protected login(): void {
    void this.auth.login(this.router.url);
  }

  protected logout(): void {
    void this.auth.logout();
  }
}
