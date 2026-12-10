import { ChangeDetectionStrategy, Component } from '@angular/core';

@Component({
  selector: 'app-showcase-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="hero">
      <h1>Ingressos que não somem na hora H</h1>
      <p>Fila virtual justa, mapa de assentos ao vivo e nenhum lugar vendido duas vezes.</p>
    </section>

    <section class="events" aria-labelledby="events-title">
      <h2 id="events-title">À venda</h2>
      <p class="empty">Nenhum evento à venda por enquanto. Volte daqui a pouco!</p>
    </section>
  `,
  styles: `
    .hero {
      padding: 2rem 0 1rem;
    }

    .hero h1 {
      margin: 0 0 0.5rem;
      font-size: clamp(1.75rem, 5vw, 2.75rem);
      line-height: 1.15;
    }

    .hero p {
      margin: 0;
      color: var(--color-muted);
      font-size: 1.125rem;
    }

    .events {
      margin-top: 2rem;
    }

    .empty {
      padding: 2rem 1rem;
      border: 1px dashed var(--color-border);
      border-radius: var(--radius);
      color: var(--color-muted);
      text-align: center;
    }
  `,
})
export class ShowcasePage {}
