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
        @if (auth.hasRole('admin')) {
          <a routerLink="/admin/caos" routerLinkActive="active">Modo caos</a>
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
      gap: 0.5rem 1.5rem;
      padding: 0.7rem 1.25rem;
      background: var(--color-rule);
      color: #fff;
    }

    .brand {
      display: inline-flex;
      align-items: center;
      gap: 0.55rem;
      color: #fff;
      font-family: var(--display);
      font-size: 1.6rem;
      font-weight: 900;
      font-stretch: 62%;
      letter-spacing: 0.02em;
      line-height: 1;
      text-transform: uppercase;
      text-decoration: none;
    }

    .brand:hover {
      color: #fff;
    }

    nav {
      display: flex;
      flex-wrap: wrap;
      gap: 0.25rem 1.1rem;
    }

    nav a {
      padding: 0.35rem 0;
      color: #cfcdc5;
      font-weight: 700;
      text-decoration: none;
    }

    nav a:hover {
      color: #fff;
    }

    nav a.active {
      color: #fff;
      box-shadow: inset 0 -3px 0 var(--color-accent);
    }

    .session {
      display: flex;
      align-items: center;
      gap: 0.75rem;
      margin-left: auto;
    }

    .greeting {
      color: #cfcdc5;
    }

    .button--ghost {
      border-color: rgb(255 255 255 / 55%);
      color: #fff;
    }

    .button--ghost:hover {
      border-color: #fff;
      background: rgb(255 255 255 / 10%);
      color: #fff;
    }

    :focus-visible {
      outline-color: #fff;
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
