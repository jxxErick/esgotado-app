import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRouteSnapshot, NavigationEnd, Router, RouterOutlet } from '@angular/router';
import { filter, map } from 'rxjs';
import { TopBar } from './core/layout/top-bar';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, TopBar],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (!bare()) {
      <app-top-bar />
    }
    <main [class.bare]="bare()">
      <router-outlet />
    </main>
  `,
  styles: `
    main {
      max-width: 72rem;
      margin: 0 auto;
      padding: 1.5rem 1rem 3rem;
    }

    main.bare {
      max-width: none;
      padding: 0;
    }
  `,
})
export class App {
  private readonly router = inject(Router);

  /** The bank's screen plays another app, so the store's bar steps aside (route data "bare"). */
  protected readonly bare = toSignal(
    this.router.events.pipe(
      filter((event) => event instanceof NavigationEnd),
      map(() => deepestChild(this.router.routerState.snapshot.root).data['bare'] === true),
    ),
    { initialValue: false },
  );
}

function deepestChild(route: ActivatedRouteSnapshot): ActivatedRouteSnapshot {
  return route.firstChild ? deepestChild(route.firstChild) : route;
}
