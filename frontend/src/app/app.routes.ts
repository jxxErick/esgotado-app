import { Routes } from '@angular/router';

export const routes: Routes = [
  {
    path: '',
    title: 'Esgotado',
    loadComponent: () =>
      import('./features/showcase/pages/showcase-page').then((page) => page.ShowcasePage),
  },
  { path: '**', redirectTo: '' },
];
